@@warning("-45")
open ReSchema

module Helpers = ReForm__Helpers
module Store = ReForm__Store

module type Config = Lenses

type fieldState =
  | Pristine
  | Valid
  | NestedErrors(array<ReSchema.childFieldError>)
  | Error(string)

type formState = Store.formState =
  | Dirty
  | Submitting
  | Pristine
  | Errored
  | SubmitFailed(option<string>)
  | Valid

type validationStrategy =
  | OnChange
  | OnDemand

// Commands of the whole form, the same at every nesting level
type root = {
  validationStrategy: validationStrategy,
  i18n: ReSchemaI18n.t,
  submit: unit => unit,
  resetForm: unit => unit,
  raiseSubmitFailed: option<string> => unit,
}

// Window on a part of the form: the whole root, a nested form or a list item. It owns no state.
// `update` always receives the latest values, so several writes in the same event add up.
type scope<'value> = {
  path: string,
  value: 'value,
  store: Store.t,
  update: (('value, Store.t) => ('value, Store.t)) => unit,
  root: root,
}

type nestedProps<'value> = {
  scope: scope<'value>,
  children: React.element,
}

// A form as seen by the one that contains it: how to render it and how to validate it
type nested<'value> = {
  component: React.component<nestedProps<'value>>,
  check: (~i18n: ReSchemaI18n.t, 'value) => array<ReSchema.pathState>,
}

type children = {children: React.element}
type itemChildren = {children: (~index: int) => React.element}

// What a field receives. The type does not depend on the form: one input component fits all.
type fieldInterface<'value> = {
  handleChange: 'value => unit,
  error: option<string>,
  state: fieldState,
  validate: unit => unit,
  value: 'value,
}

module Make = (Config: Config) => {
  module ReSchema = ReSchema.Make(Config)
  module Validation = ReSchema.Validation

  type formState = formState
  type validationStrategy = validationStrategy

  type form = {
    formState: formState,
    values: Config.state,
    fieldsState: array<(ReSchema.field, fieldState)>,
  }

  type api = {
    scope: scope<Config.state>,
    state: form,
    values: Config.state,
    formState: formState,
    validationStrategy: validationStrategy,
    fieldsState: array<(ReSchema.field, fieldState)>,
    isSubmitting: bool,
    isDirty: bool,
    isPristine: bool,
    getFieldState: 'a. Config.field<'a> => fieldState,
    getFieldError: 'a. Config.field<'a> => option<string>,
    getNestedFieldError: 'a. (Config.field<'a>, int) => option<string>,
    handleChange: 'a. (Config.field<'a>, 'a) => unit,
    handleChangeWithCallback: 'a. (Config.field<'a>, 'a => 'a) => unit,
    arrayPush: 'a. (Config.field<array<'a>>, 'a) => unit,
    arrayUpdateByIndex: 'a. (~field: Config.field<array<'a>>, ~index: int, 'a) => unit,
    arrayRemoveByIndex: 'a. (Config.field<array<'a>>, int) => unit,
    arrayRemoveBy: 'a. (Config.field<array<'a>>, 'a => bool) => unit,
    nest: 'a 'child. (
      Config.field<'a>,
      ~get: 'a => option<'child>,
      ~set: 'child => 'a,
    ) => option<scope<'child>>,
    nestItems: 'item. Config.field<array<'item>> => array<(string, scope<'item>)>,
    submit: unit => unit,
    onSubmit: ReactEvent.Form.t => unit,
    resetForm: unit => unit,
    setValues: (Config.state => Config.state) => unit,
    setFieldValue: 'a. (Config.field<'a>, 'a, ~shouldValidate: bool=?, unit) => unit,
    validateField: 'a. Config.field<'a> => unit,
    validateForm: unit => unit,
    validateFields: array<ReSchema.field> => array<fieldState>,
    validateExcept: array<ReSchema.field> => bool,
    raiseSubmitFailed: option<string> => unit,
  }

  type onSubmitAPI = {
    state: form,
    raiseSubmitFailed: option<string> => unit,
  }

  type fieldInterface<'value> = fieldInterface<'value>

  let formContext: React.Context.t<option<api>> = React.createContext(None)

  let useFormContext = () => React.useContext(formContext)
  let useFormExn = () => useFormContext()->Option.getOrThrow
  let useField = field => {
    let {handleChange, getFieldError, getFieldState, validateField, state} = useFormExn()
    {
      handleChange: value => handleChange(field, value),
      error: getFieldError(field),
      state: getFieldState(field),
      validate: () => validateField(field),
      value: state.values->Config.get(field),
    }
  }

  module Provider = {
    module Context = {
      let make = React.Context.provider(formContext)
    }

    @react.component
    let make = (~value: api, ~children) => {
      <Context value={Some(value)}> children </Context>
    }
  }

  module Field = {
    @react.component
    let make = (~field: Config.field<'a>, ~render: fieldInterface<'a> => React.element) => {
      let fieldInterface = useField(field)
      render(fieldInterface)
    }
  }

  let fieldPath = (path, field) => Store.join(path, ReSchema.fieldName(field))

  let readFieldState = (store: Store.t, path, field): fieldState => {
    let path = fieldPath(path, field)
    switch store.leaves->Dict.get(path) {
    | Some(Failed(error)) => Error(error)
    | (Some(Passed) | None) as own =>
      switch store->Store.errorsUnder(path) {
      | [] => own == None ? Pristine : Valid
      | errors =>
        NestedErrors(
          errors->Array.map(((key, error)): childFieldError => {
            path: store->Store.toSchemaPath(path, key),
            error,
          }),
        )
      }
    }
  }

  let readForm = (store: Store.t, path, values, schema): form => {
    formState: store.formState,
    values,
    fieldsState: ReSchema.schemaFields(schema)->Array.map(field => (
      field,
      readFieldState(store, path, field),
    )),
  }

  // Only looks at the field itself: its content has its own errors
  let checkOwn = (store, ~path, ~i18n, field, values, schema) =>
    store->Store.record(
      path,
      ReSchema.checkField(~i18n, field, values, schema)->Array.filter(state =>
        state.path->Array.length == 1
      ),
    )

  // A visible error is computed again as soon as its field changes. Everything else waits for the
  // submit, except with `OnChange`.
  let revalidate = (store, ~path, ~root: root, field, values, schema) => {
    let ownPath = fieldPath(path, field)
    root.validationStrategy == OnChange || store->Store.isFailed(ownPath)
      ? store->checkOwn(~path, ~i18n=root.i18n, field, values, schema)
      : store
  }

  external toArray: 'a => array<unknown> = "%identity"

  let forgetReplaced = (store, path, before: 'a, after: 'a) =>
    Array.isArray(before) && Array.isArray(after)
      ? store->Store.reconcile(path, toArray(before), toArray(after))
      : store->Store.dropUnder(path)

  // The api is the same at every level: only the window changes
  let makeApi = (~scope: scope<Config.state>, ~schema: Validation.schema): api => {
    let {path, value: values, store, update, root} = scope
    let {i18n} = root

    let changeWith = (~shouldValidate=true, field, fn, forget) =>
      update((values, store) => {
        let before = Config.get(values, field)
        let after = fn(before)
        let values = Config.set(values, field, after)
        let ownPath = fieldPath(path, Field(field))
        let store = store->forget(ownPath, before, after)->Store.markChanged
        (
          values,
          shouldValidate ? store->revalidate(~path, ~root, Field(field), values, schema) : store,
        )
      })

    let change = (~shouldValidate=?, field, fn) =>
      changeWith(~shouldValidate?, field, fn, forgetReplaced)

    let keepItems = (field, isKept) =>
      changeWith(
        field,
        items => items->Array.filterWithIndex(isKept),
        (store, path, before, _) =>
          store->Store.keepItems(path, ~length=before->Array.length, index =>
            before->Array.get(index)->Option.mapOr(false, item => isKept(item, index))
          ),
      )

    let nest = (field, ~get, ~set) =>
      get(Config.get(values, field))->Option.map(value => {
        path: fieldPath(path, Field(field)),
        value,
        store,
        root,
        update: fn =>
          update((values, store) =>
            switch get(Config.get(values, field)) {
            | None => (values, store)
            | Some(child) =>
              let (child, store) = fn(child, store)
              let values = Config.set(values, field, set(child))
              (values, store->revalidate(~path, ~root, Field(field), values, schema))
            }
          ),
      })

    let nestItems = field => {
      let listPath = fieldPath(path, Field(field))
      let items = Config.get(values, field)
      let keys = store->Store.keysOf(listPath, ~length=items->Array.length)
      items->Array.mapWithIndex((value, index) => {
        let key = keys->Array.getUnsafe(index)
        (
          key,
          {
            path: Store.join(listPath, key),
            value,
            store,
            root,
            update: fn =>
              update((values, store) => {
                let items = Config.get(values, field)
                let index =
                  store->Store.keysOf(listPath, ~length=items->Array.length)->Array.indexOf(key)
                switch items->Array.get(index) {
                | None => (values, store)
                | Some(item) =>
                  let (item, store) = fn(item, store)
                  let items = items->Array.mapWithIndex((other, i) => i == index ? item : other)
                  let values = Config.set(values, field, items)
                  (values, store->revalidate(~path, ~root, Field(field), values, schema))
                }
              }),
          },
        )
      })
    }

    let getFieldState = field => readFieldState(store, path, Field(field))

    let validateFields = (fields: array<ReSchema.field>) => {
      let check = values =>
        fields->Array.flatMap(field => ReSchema.checkField(~i18n, field, values, schema))
      update((values, store) => {
        let store =
          fields->Array.reduce(store, (store, field) =>
            store->Store.forgetErrors(fieldPath(path, field))
          )
        (values, store->Store.record(path, check(values)))
      })
      let checked = store->Store.forgetErrors(path)->Store.record(path, check(values))
      fields->Array.map(field => readFieldState(checked, path, field))
    }

    // For a form in steps: checks the current step without flagging the fields of the next ones
    let validateExcept = excluded => {
      let names = excluded->Array.map(ReSchema.fieldName)
      ReSchema.schemaFields(schema)
      ->Array.filter(field => !(names->Array.includes(ReSchema.fieldName(field))))
      ->validateFields
      ->Array.every(state =>
        switch state {
        | Error(_) | NestedErrors(_) => false
        | Pristine | Valid => true
        }
      )
    }

    let state = readForm(store, path, values, schema)

    {
      scope,
      state,
      values,
      formState: store.formState,
      validationStrategy: root.validationStrategy,
      fieldsState: state.fieldsState,
      isSubmitting: store.formState == Submitting,
      isDirty: store.isDirty,
      isPristine: store.formState == Pristine,
      getFieldState,
      getFieldError: field =>
        switch getFieldState(field) {
        | Error(error) => Some(error)
        | NestedErrors(_) | Pristine | Valid => None
        },
      getNestedFieldError: (field, index) =>
        switch getFieldState(field) {
        | NestedErrors(errors) =>
          errors
          ->Array.find(({path}) => path->Array.get(0) == Some(Index(index)))
          ->Option.map(({error}) => error)
        | Error(_) | Pristine | Valid => None
        },
      handleChange: (field, value) => change(field, _ => value),
      handleChangeWithCallback: (field, fn) => change(field, fn),
      setFieldValue: (field, value, ~shouldValidate=true, ()) =>
        change(~shouldValidate, field, _ => value),
      setValues: fn => update((values, store) => (fn(values), store->Store.markChanged)),
      arrayPush: (field, entry) => change(field, items => items->Array.concat([entry])),
      arrayUpdateByIndex: (~field, ~index, value) =>
        change(field, items =>
          items->Array.mapWithIndex((current, i) => i == index ? value : current)
        ),
      arrayRemoveBy: (field, predicate) => keepItems(field, (item, _) => !predicate(item)),
      arrayRemoveByIndex: (field, index) => keepItems(field, (_, i) => i != index),
      nest,
      nestItems,
      validateField: field => validateFields([Field(field)])->ignore,
      validateFields,
      validateExcept,
      validateForm: () =>
        update((values, store) => {
          let states = ReSchema.check(~i18n, values, schema)
          let store = store->Store.forgetErrors(path)->Store.record(path, states)
          let formState: formState = switch (path, ReSchema.isValid(states)) {
          | (_, false) => Errored
          | ("", true) => Valid
          // The rest of the form has not been checked
          | (_, true) => store.formState
          }
          (values, {...store, formState})
        }),
      submit: root.submit,
      onSubmit: event => Helpers.handleSubmit(root.submit, event),
      resetForm: root.resetForm,
      raiseSubmitFailed: root.raiseSubmitFailed,
    }
  }

  let makeNested = (schema: Validation.schema): nested<Config.state> => {
    component: React.component(({scope, children}) =>
      <Provider value={makeApi(~scope, ~schema)}> {children} </Provider>
    ),
    check: (~i18n, values) => ReSchema.check(~i18n, values, schema),
  }

  // The following functions make the component that opens a nested form. It renders nothing when the
  // value is missing. Call them once, at module level.

  // For a value that only exists in some cases, such as a variant constructor
  let nestedCaseField = (
    field: Config.field<'a>,
    ~get: 'a => option<'value>,
    ~set: 'value => 'a,
    nested: nested<'value>,
  ): React.component<children> =>
    React.component(({children}: children) =>
      switch useFormExn().nest(field, ~get, ~set) {
      | None => React.null
      | Some(scope) => React.createElement(nested.component, {scope, children})
      }
    )

  let nestedField = (field: Config.field<'value>, nested) =>
    nestedCaseField(field, ~get=value => Some(value), ~set=value => value, nested)

  let nestedOptionField = (field: Config.field<option<'value>>, nested) =>
    nestedCaseField(field, ~get=value => value, ~set=value => Some(value), nested)

  let nestedArrayField = (
    field: Config.field<array<'value>>,
    nested: nested<'value>,
  ): React.component<itemChildren> =>
    React.component(({children}: itemChildren) =>
      useFormExn().nestItems(field)
      ->Array.mapWithIndex(((key, scope), index) =>
        <React.Fragment key>
          {React.createElement(nested.component, {scope, children: children(~index)})}
        </React.Fragment>
      )
      ->React.array
    )

  type attempt = {
    id: int,
    values: Config.state,
    accepted: bool,
  }

  type snapshot = {
    values: Config.state,
    store: Store.t,
    attempt: option<attempt>,
  }

  // `onSubmit` resolves once the server has answered: `Ok()` when everything is saved, the error
  // message otherwise. Until then the form is `Submitting` and ignores further submits.
  let use = (
    ~initialState,
    ~schema: Validation.schema,
    ~onSubmit: onSubmitAPI => promise<result<unit, string>>,
    ~onSubmitFail: onSubmitAPI => unit=ignore,
    ~i18n=ReSchemaI18n.default,
    ~validationStrategy=OnDemand,
  ) => {
    let ({values, store, attempt}, send) = React.useReducer(
      (state, transition: snapshot => snapshot) => transition(state),
      {values: initialState, store: Store.empty, attempt: None},
    )

    let setFormState = formState => send(state => {...state, store: {...state.store, formState}})

    let raiseSubmitFailed = error => setFormState(SubmitFailed(error))

    let submit = () =>
      send(state =>
        if state.store.formState == Submitting {
          state
        } else {
          let states = ReSchema.check(~i18n, state.values, schema)
          let accepted = ReSchema.isValid(states)
          let store = state.store->Store.forgetErrors("")->Store.record("", states)
          {
            ...state,
            store: {...store, formState: accepted ? Submitting : Errored},
            attempt: Some({
              id: state.attempt->Option.mapOr(0, ({id}) => id) + 1,
              values: state.values,
              accepted,
            }),
          }
        }
      )

    let sendAttempt = async (api, ~id, ~values) => {
      let result = switch await onSubmit(api) {
      | Ok() => Ok()
      | Error(error) => Error(Some(error))
      | exception error =>
        Console.error(error)
        Error(None)
      }
      send(state => {
        // The form was reset or `raiseSubmitFailed` was called meanwhile: the answer no longer matters
        let isCurrent =
          state.store.formState == Submitting &&
            state.attempt->Option.mapOr(false, attempt => attempt.id == id)
        let store = switch result {
        | _ if !isCurrent => state.store
        | Error(error) => {...state.store, formState: SubmitFailed(error)}
        | Ok() if state.values === values => {...state.store, formState: Valid, isDirty: false}
        // Changed while sending: those changes are not saved
        | Ok() => {...state.store, formState: Dirty}
        }
        {...state, store}
      })
    }

    let handledAttempt = React.useRef(0)
    React.useEffect1(() => {
      switch attempt {
      | Some({id, values, accepted}) if id != handledAttempt.current =>
        handledAttempt.current = id
        let api = {state: readForm(store, "", values, schema), raiseSubmitFailed}
        accepted ? sendAttempt(api, ~id, ~values)->ignore : onSubmitFail(api)
      | Some(_) | None => ()
      }
      None
    }, [attempt])

    makeApi(
      ~schema,
      ~scope={
        path: "",
        value: values,
        store,
        update: fn =>
          send(state => {
            let (values, store) = fn(state.values, state.store)
            {...state, values, store}
          }),
        root: {
          validationStrategy,
          i18n,
          submit,
          resetForm: () => send(state => {...state, values: initialState, store: Store.empty}),
          raiseSubmitFailed,
        },
      },
    )
  }
}
