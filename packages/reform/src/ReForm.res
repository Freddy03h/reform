module Helpers = ReForm__Helpers
module Rule = ReForm__Rule
module Store = ReForm__Store
module Update = ReForm__Update
module Watch = ReForm__Watch

module type Config = {
  @@uncurried.swap
  type field<'a>
  type state
  let get: (state, field<'a>) => 'a
  let set: (state, field<'a>, 'a) => state
}

type formState = Store.formState =
  | Dirty
  | Submitting
  | Pristine
  | Errored
  | SubmitFailed(option<string>)
  | Valid

type status = {formState: formState, isDirty: bool}

// When a field shows its error: at the first submit, or as soon as it changes. From then on the
// error always follows the input.
type validationStrategy =
  | OnChange
  | OnDemand

// The whole form, without the type of its values. The same at every nesting level.
type root = {
  getStore: unit => Store.t,
  subscribe: (unit => unit) => unit => unit,
  getValidationStrategy: unit => validationStrategy,
  submit: unit => unit,
  resetForm: unit => unit,
  // The current values become the saved ones
  restart: unit => unit,
  // The form leaves the page: runs the cancel function of a pending submit
  cancel: unit => unit,
}

// How a submit ends: everything is saved, some fields are refused, or the whole form failed.
// `Refused` takes the same errors as a rule gives.
type answer =
  | Saved
  | Refused(array<Rule.issue>)
  | Failed(string)

// Window on a part of the form: the whole root, a nested form or an array item. It owns no state.
// `update` always receives the latest values, so several writes in the same event add up.
type scope<'value> = {
  path: string,
  read: unit => 'value,
  update: (('value, Store.t) => ('value, Store.t)) => unit,
  root: root,
}

type nestedProps<'value> = {
  scope: scope<'value>,
  children: React.element,
}

// A form as seen by the one that contains it
type nested<'value> = React.component<nestedProps<'value>>

type children = {children: React.element}
type itemChildren = {children: (~index: int) => React.element}

// What a field receives. The type does not depend on the form: one input component fits all.
type fieldInterface<'value> = {
  // Unique in the form and stable, array items included: made for the name and id of an input
  name: string,
  handleChange: 'value => unit,
  error: option<string>,
  validate: unit => unit,
  value: 'value,
}

let rootContext: React.Context.t<option<root>> = React.createContext(None)

module RootProvider = {
  let make = React.Context.provider(rootContext)
}

let getStatus = root => {
  let {formState, isDirty}: Store.t = root.getStore()
  {formState, isDirty}
}

let useInProviderExn = context =>
  React.useContext(context)->Option.getOrThrow(
    ~message="ReForm: this component must be rendered inside the Provider of its form",
  )

let useRootExn = () => useInProviderExn(rootContext)

// Status of the whole form, readable from any level without knowing its type
let useStatus = () => {
  let root = useRootExn()
  Watch.use(~subscribe=root.subscribe, () => getStatus(root))
}

type fieldError = {name: string, message: string}

let getErrors = (root): array<fieldError> => {
  let store: Store.t = root.getStore()
  store.errors
  ->Dict.toArray
  ->Array.filter(((name, _)) => name != "" && store->Store.isShown(name))
  ->Array.map(((name, message)) => {name, message})
}

// Visible errors of the whole form, in the order of the rules
let useErrors = () => {
  let root = useRootExn()
  Watch.use(~subscribe=root.subscribe, () => getErrors(root))
}

// A constructor without argument compiles to its name: `Title` is "Title". The one of an array item,
// `TagsAt(0)`, is an object: it stands for the first item of `Tags`.
type itemField = {@as("TAG") tag: string, @as("_0") index: int}

@unboxed
type compiledField =
  | Whole(string)
  | Item(itemField)

external compiled: 'field => compiledField = "%identity"

let segmentsOf = (field): array<Rule.segment> =>
  switch compiled(field) {
  | Whole(name) => [Name(name)]
  | Item({tag, index}) => [Name(tag->String.replaceRegExp(/At(Exn)?$/, "")), Index(index)]
  }

external toArray: 'a => array<unknown> = "%identity"

let forgetReplaced = (store, path, before: 'a, after: 'a) =>
  if Array.isArray(before) && Array.isArray(after) {
    store->Store.reconcile(path, toArray(before), toArray(after))
  } else if Watch.isPlain(after) {
    store->Store.hideContent(path)
  } else {
    store
  }

module Make = (Config: Config) => {
  module Rule = Rule

  type rec anyField = Field(Config.field<'a>): anyField

  type api = {
    scope: scope<Config.state>,
    // One-off reads, for an event handler. To render a value: `useWatch`.
    getValues: unit => Config.state,
    getFieldError: 'a. Config.field<'a> => option<string>,
    // Visible errors of the whole form, as `useErrors`
    getErrors: unit => array<fieldError>,
    getStatus: unit => status,
    handleChange: 'a. (Config.field<'a>, 'a) => unit,
    arrayPush: 'a. (Config.field<array<'a>>, 'a) => unit,
    arrayUpdateByIndex: 'a. (~field: Config.field<array<'a>>, ~index: int, 'a) => unit,
    arrayRemoveByIndex: 'a. (Config.field<array<'a>>, int) => unit,
    arrayRemoveBy: 'a. (Config.field<array<'a>>, 'a => bool) => unit,
    validateField: 'a. Config.field<'a> => unit,
    validateFields: array<anyField> => bool,
    validateExcept: array<anyField> => bool,
    // For an error that no rule can find, such as a name already taken. See `issue`.
    addErrors: array<Rule.issue> => unit,
    submit: unit => unit,
    onSubmit: ReactEvent.Form.t => unit,
    // Back to the last saved values. With `~values`, starts again from these instead: they count as
    // saved, and nothing is left from the previous input.
    resetForm: (~values: Config.state=?) => unit,
  }

  // What `onSubmit` receives. `output` is what `parse` built.
  type submission<'output> = {
    output: 'output,
    form: api,
    send: answer => unit,
  }

  type rec fieldRule = On(Config.field<'value>, Rule.t<'value, 'output>): fieldRule

  type check = {
    check: 'value 'output. (Config.field<'value>, Rule.t<'value, 'output>) => option<'output>,
    rules: array<fieldRule> => unit,
  }

  // Rule of the whole form. `check` returns the converted value of a field, or `None` after noting
  // its error: the result can only be built when every field it uses is valid. `rules` checks the
  // fields that are sent as they were typed.
  let parser = (build: (Config.state, check) => option<'output>): Rule.t<Config.state, 'output> =>
    values => {
      let found = []
      let check = (field, rule) =>
        switch rule(Config.get(values, field)) {
        | Ok(value) => Some(value)
        | Error(issues) =>
          found->Array.pushMany(issues->Rule.under(segmentsOf(field)))
          None
        }
      let rules = list => list->Array.forEach((On(field, rule)) => check(field, rule)->ignore)

      switch build(values, {check, rules}) {
      | Some(output) if found->Array.isEmpty => Ok(output)
      | None if found->Array.isEmpty => Rule.error("Form refused without a field error")
      | Some(_) | None => Error(found)
      }
    }

  // An error on a field, to answer from `onSubmit` or for `addErrors`
  let issue = (field: Config.field<'a>, message): Rule.issue => {path: segmentsOf(field), message}

  // For a form sent as it was typed: only lists the rules, `parse` returns the values unchanged.
  // To send something else than the input, use `parser`.
  let rules = (rulesOf: Config.state => array<fieldRule>): Rule.t<Config.state, Config.state> =>
    parser((values, {rules}) => {
      rules(rulesOf(values))
      Some(values)
    })

  // `onSubmit` for a function that returns a promise. When something must be cancelled, or done
  // with the form afterwards, write `onSubmit` itself.
  let promise = (save: 'output => promise<result<unit, array<Rule.issue>>>) =>
    ({output, send}: submission<'output>): option<unit => unit> => {
      let run = async () =>
        switch await save(output) {
        | Ok() => send(Saved)
        | Error(issues) => send(Refused(issues))
        | exception error =>
          Console.error(error)
          send(Refused([]))
        }
      run()->ignore
      None
    }

  let formContext: React.Context.t<option<api>> = React.createContext(None)

  module Context = {
    let make = React.Context.provider(formContext)
  }

  module Provider = {
    @react.component
    let make = (~value: api, ~children) =>
      <RootProvider value={Some(value.scope.root)}>
        <Context value={Some(value)}> {children} </Context>
      </RootProvider>
  }

  // Never renders the component again: see `useWatch` and `useField`
  let useFormExn = () => useInProviderExn(formContext)

  // Values read by the component, which only renders again when they change
  let useWatch = ({scope}: api, select: Config.state => 'selected) =>
    Watch.use(~subscribe=scope.root.subscribe, () => select(scope.read()))

  let useField = field => {
    let {scope, getFieldError, handleChange, validateField} = useFormExn()
    let (name, value, error) = Watch.use(~subscribe=scope.root.subscribe, () => (
      scope.root.getStore()->Store.resolve(scope.path, segmentsOf(field)),
      Config.get(scope.read(), field),
      getFieldError(field),
    ))
    {
      name,
      value,
      error,
      handleChange: value => handleChange(field, value),
      validate: () => validateField(field),
    }
  }

  module Field = {
    @react.component
    let make = (~field: Config.field<'a>, ~render: fieldInterface<'a> => React.element) =>
      render(useField(field))
  }

  let arrayPath = ({path, root}: scope<Config.state>, field) =>
    root.getStore()->Store.resolve(path, segmentsOf(field))

  let itemKeysOf = ({scope}: api, field: Config.field<array<'a>>) =>
    Watch.use(~subscribe=scope.root.subscribe, () =>
      scope.root.getStore()->Store.keysOf(
        arrayPath(scope, field),
        ~length=Config.get(scope.read(), field)->Array.length,
      )
    )

  // React keys of the items of an array, stable when it changes. For an array of plain values, such
  // as strings; `nestedArrayField` takes care of an array of forms.
  let useItemKeys = field => useFormExn()->itemKeysOf(field)

  // The api is the same at every level: only the window changes
  let makeApi = (scope: scope<Config.state>): api => {
    let {path, read, update, root} = scope
    let pathOf = (store, field) => store->Store.resolve(path, segmentsOf(field))

    let changeWith = (field, fn, forget) =>
      update((values, store) => {
        let before = Config.get(values, field)
        let after = fn(before)
        let ownPath = store->pathOf(field)
        let store = store->forget(ownPath, before, after)->Store.dropGiven(ownPath)
        (
          Config.set(values, field, after),
          switch root.getValidationStrategy() {
          | OnChange => store->Store.showOnly(ownPath)
          | OnDemand => store
          },
        )
      })

    let change = (field, fn) => changeWith(field, fn, forgetReplaced)

    let keepItems = (field, isKept) =>
      changeWith(
        field,
        items => items->Array.filterWithIndex(isKept),
        (store, path, before, _) =>
          store->Store.keepItems(path, ~length=before->Array.length, index =>
            before->Array.get(index)->Option.mapOr(false, item => isKept(item, index))
          ),
      )

    let validateFields = fields => {
      update((values, store) => (
        values,
        fields->Array.reduce(store, (store, Field(field)) =>
          store->Store.show(store->pathOf(field))
        ),
      ))
      let store = root.getStore()
      !(fields->Array.some((Field(field)) => store->Store.hasErrors(store->pathOf(field))))
    }

    {
      scope,
      getValues: read,
      getFieldError: field => {
        let store = root.getStore()
        store->Store.shownError(store->pathOf(field))
      },
      getErrors: () => getErrors(root),
      getStatus: () => getStatus(root),
      handleChange: (field, value) => change(field, _ => value),
      arrayPush: (field, entry) => change(field, items => items->Array.concat([entry])),
      arrayUpdateByIndex: (~field, ~index, value) =>
        change(field, items =>
          items->Array.mapWithIndex((current, i) => i == index ? value : current)
        ),
      arrayRemoveBy: (field, predicate) => keepItems(field, (item, _) => !predicate(item)),
      arrayRemoveByIndex: (field, index) => keepItems(field, (_, i) => i != index),
      validateField: field => validateFields([Field(field)])->ignore,
      validateFields,
      // For a form in steps: checks the current step without flagging the fields of the next ones
      validateExcept: excluded => {
        let pathsOf = store => excluded->Array.map((Field(field)) => store->pathOf(field))
        update((values, store) => (values, store->Store.showExcept(path, store->pathsOf)))
        let store = root.getStore()
        !(store->Store.hasErrors(path, ~except=store->pathsOf))
      },
      addErrors: issues =>
        update((values, store) => {
          let (store, whole) = store->Store.give(path, issues)
          (values, whole->Option.isSome ? {...store, formState: SubmitFailed(whole)} : store)
        }),
      submit: root.submit,
      onSubmit: event => Helpers.handleSubmit(root.submit, event),
      resetForm: (~values=?) =>
        switch values {
        | None => root.resetForm()
        | Some(values) =>
          update((_, store) => (values, store))
          root.restart()
        },
    }
  }

  let nested: nested<Config.state> = React.component(({scope, children}) => {
    let api = React.useMemo1(() => makeApi(scope), [scope])
    <Provider value=api> {children} </Provider>
  })

  // A component may read its window right after its value is gone, before its parent removes it: it
  // then gets the last known value.
  let makeScope = (parent: scope<Config.state>, ~path, ~get, ~set): scope<'value> => {
    let last = ref(None)
    {
      path,
      root: parent.root,
      read: () => {
        switch get(parent.read(), parent.root.getStore()) {
        | Some(_) as found => last := found
        | None => ()
        }
        last.contents->Option.getOrThrow
      },
      update: fn =>
        parent.update((values, store) =>
          switch get(values, store) {
          | None => (values, store)
          | Some(value) =>
            let (value, changed) = fn(value, store)
            (set(values, store, value), changed)
          }
        ),
    }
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
    React.component(({children}: children) => {
      let api = useFormExn()
      let isPresent = useWatch(api, values => get(Config.get(values, field))->Option.isSome)
      let scope = React.useMemo1(
        () =>
          makeScope(
            api.scope,
            ~path=api.scope.root.getStore()->Store.resolve(api.scope.path, segmentsOf(field)),
            ~get=(values, _) => get(Config.get(values, field)),
            ~set=(values, _, value) => Config.set(values, field, set(value)),
          ),
        [api],
      )
      isPresent ? React.createElement(nested, {scope, children}) : React.null
    })

  let nestedField = (field: Config.field<'value>, nested) =>
    nestedCaseField(field, ~get=value => Some(value), ~set=value => value, nested)

  let nestedOptionField = (field: Config.field<option<'value>>, nested) =>
    nestedCaseField(field, ~get=value => value, ~set=value => Some(value), nested)

  type itemProps = {api: api, itemKey: string, children: React.element}

  let nestedArrayField = (
    field: Config.field<array<'value>>,
    nested: nested<'value>,
  ): React.component<itemChildren> => {
    let item = React.component(({api: {scope}, itemKey, children}) => {
      let scope = React.useMemo2(() => {
        let path = arrayPath(scope, field)
        let indexIn = (store, items) =>
          store->Store.keysOf(path, ~length=items->Array.length)->Array.indexOf(itemKey)
        makeScope(
          scope,
          ~path=Store.join(path, itemKey),
          ~get=(values, store) => {
            let items = Config.get(values, field)
            items->Array.get(store->indexIn(items))
          },
          ~set=(values, store, value) => {
            let items = Config.get(values, field)
            let index = store->indexIn(items)
            Config.set(
              values,
              field,
              items->Array.mapWithIndex((other, i) => i == index ? value : other),
            )
          },
        )
      }, (scope, itemKey))
      React.createElement(nested, {scope, children})
    })

    React.component(({children}: itemChildren) => {
      let api = useFormExn()
      api
      ->itemKeysOf(field)
      ->Array.mapWithIndex((itemKey, index) =>
        <React.Fragment key=itemKey>
          {React.createElement(item, {api, itemKey, children: children(~index)})}
        </React.Fragment>
      )
      ->React.array
    })
  }

  type config<'output> = {
    parse: Rule.t<Config.state, 'output>,
    onSubmit: submission<'output> => option<unit => unit>,
    onSubmitFail: api => unit,
    validationStrategy: validationStrategy,
  }

  type snapshot = {
    values: Config.state,
    // Last values known to the server: what `resetForm` restores
    saved: Config.state,
    store: Store.t,
    // Number of the last submit: an answer to an older one is ignored
    attempt: int,
    cancel: option<unit => unit>,
  }

  type action =
    | Write((Config.state, Store.t) => (Config.state, Store.t))
    | Submit
    | Started(int, option<unit => unit>)
    | Answer(int, Config.state, answer)
    | Reset(Config.state)
    | Leave

  let makeRoot = (~initialState, config: React.ref<config<'output>>): api => {
    let withErrors = ({values, store} as snapshot) => {
      ...snapshot,
      store: store->Store.withIssues(
        switch config.current.parse(values) {
        | Ok(_) => []
        | Error(issues) => issues
        },
      ),
    }

    let settle = ({values, saved, store} as snapshot, ~isChanged) => {
      ...snapshot,
      store: store->Store.settle(~isDirty=!Watch.isEqual(values, saved), ~isChanged),
    }

    let withFormState = ({store} as snapshot, formState) => {
      ...snapshot,
      store: {...store, formState},
    }

    let form = ref(None)
    let withForm = fn => form.contents->Option.forEach(fn)

    let reducer = (snapshot, action): Update.update<snapshot, action> => {
      let {values, saved, store, attempt, cancel} = snapshot
      let isSubmitting = store.formState == Submitting

      switch action {
      | Write(fn) =>
        let (values, store) = fn(values, store)
        Update(
          {...snapshot, values, store}
          ->withErrors
          ->settle(~isChanged=values !== snapshot.values),
        )

      | Submit if isSubmitting => NoUpdate

      | Submit =>
        let store = {...store, given: dict{}}->Store.show("")

        switch config.current.parse(values) {
        | Ok(output) =>
          let id = attempt + 1
          UpdateWithSideEffects(
            {
              ...snapshot,
              store: {...store, errors: dict{}, formState: Submitting},
              attempt: id,
            },
            send =>
              withForm(form => {
                let answer = answer => send(Answer(id, values, answer))
                switch config.current.onSubmit({output, form, send: answer}) {
                | cancel => send(Started(id, cancel))
                | exception error =>
                  Console.error(error)
                  answer(Refused([]))
                }
              }),
          )

        | Error(issues) =>
          // An error of the whole form has no field to be shown on
          let formState = switch issues->Array.find(({path}) => path->Array.isEmpty) {
          | Some({message}) => SubmitFailed(Some(message))
          | None => Errored
          }
          UpdateWithSideEffects(
            {...snapshot, store}->withErrors->withFormState(formState),
            _ => withForm(config.current.onSubmitFail),
          )
        }

      // The form was reset or sent again meanwhile, or this submit already has its answer
      | Started(id, _) | Answer(id, _, _) if !isSubmitting || id != attempt => NoUpdate

      | Started(_, None) => NoUpdate
      | Started(_, cancel) => Update({...snapshot, cancel})

      | Answer(_, sent, Saved) =>
        // What changed while sending is not saved
        let isDirty = !Watch.isEqual(values, sent)
        Update({
          ...snapshot,
          saved: sent,
          store: {...store, isDirty, formState: isDirty ? Dirty : Valid},
          cancel: None,
        })

      | Answer(_, _, Refused(issues)) =>
        let (store, whole) = store->Store.give("", issues)
        let isOnFields = whole == None && !(issues->Array.isEmpty)
        Update(
          {...snapshot, store, cancel: None}
          ->withErrors
          ->withFormState(isOnFields ? Errored : SubmitFailed(whole)),
        )

      | Answer(_, _, Failed(message)) =>
        Update({...snapshot, cancel: None}->withFormState(SubmitFailed(Some(message))))

      | Reset(values) =>
        UpdateWithSideEffects(
          {values, saved: values, store: Store.empty, attempt, cancel: None}->withErrors,
          _ => cancel->Option.forEach(cancel => cancel()),
        )

      | Leave =>
        switch cancel {
        | None => NoUpdate
        | Some(cancel) =>
          UpdateWithSideEffects(
            {...snapshot, cancel: None}
            ->withFormState(Watch.isEqual(values, saved) ? Pristine : Dirty)
            ->withErrors,
            _ => cancel(),
          )
        }
      }
    }

    let {getState, send, subscribe} = Update.make(
      reducer,
      withErrors({
        values: initialState,
        saved: initialState,
        store: Store.empty,
        attempt: 0,
        cancel: None,
      }),
    )

    let api = makeApi({
      path: "",
      read: () => getState().values,
      update: fn => send(Write(fn)),
      root: {
        getStore: () => getState().store,
        subscribe,
        getValidationStrategy: () => config.current.validationStrategy,
        submit: () => send(Submit),
        resetForm: () => send(Reset(getState().saved)),
        restart: () => send(Reset(getState().values)),
        cancel: () => send(Leave),
      },
    })
    form := Some(api)
    api
  }

  // `parse` converts the input, and `onSubmit` receives its result.
  //
  // `onSubmit` is a side effect: it starts the work, answers with `send(Saved)`,
  // `send(Refused(…))` or `send(Failed(…))`, and may return a function that cancels the work. ReForm
  // calls it when the form is reset or leaves the page. Until the answer, the form is `Submitting`
  // and ignores further submits. With async/await: `~onSubmit=Form.promise(async values => …)`.
  //
  // `onSubmitFail` runs when a rule refuses the input.
  let use = (
    ~initialState,
    ~parse: Rule.t<Config.state, 'output>,
    ~onSubmit: submission<'output> => option<unit => unit>,
    ~onSubmitFail=(_: api) => (),
    ~validationStrategy=OnDemand,
  ): api => {
    let latest = {parse, onSubmit, onSubmitFail, validationStrategy}
    let config = React.useRef(latest)
    React.useInsertionEffectOnEveryRender(() => {
      config.current = latest
      None
    })
    let (form, _) = React.useState(() => makeRoot(~initialState, config))
    React.useEffect1(() => Some(form.scope.root.cancel), [form])
    form
  }
}
