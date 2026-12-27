module Equal = ReForm__Equal
module Helpers = ReForm__Helpers
module Rule = ReForm__Rule
module StandardSchema = ReForm__StandardSchema
module Store = ReForm__Store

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

type fieldError = {name: string, message: string}

// The whole form, without the type of its values. The same at every nesting level.
type root = {
  store: Store.t,
  // Both keep their identity until their content changes: what reads them renders less often
  status: status,
  errors: array<fieldError>,
  validationStrategy: validationStrategy,
  submit: unit => unit,
  resetForm: unit => unit,
  // The current values become the saved ones
  restart: unit => unit,
}

// How a submit ends: everything is saved, some fields are refused, or the whole form failed.
// `Refused` takes the same errors as a rule gives.
type answer =
  | Saved
  | Refused(array<Rule.issue>)
  | Failed(string)

// Window on a part of the form: the whole root, a nested form or an array item. It owns no state.
type scope<'value> = {
  path: string,
  value: 'value,
  // Always receives the latest values, so several writes in the same event add up. Its identity never
  // changes: what depends on it can be memoized.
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

let missingProvider = "ReForm: this component must be rendered inside the Provider of its form"

let useInProviderExn = context =>
  React.useContext(context)->Option.getOrThrow(~message=missingProvider)

// Nothing renders with a context in React Server Components, so React has no `createContext` there.
// A form must exist all the same: the server checks again what it receives, with the same `parse`.
@module("react") external contextMaker: option<unknown> = "createContext"
external withoutContext: {.} => React.Context.t<'a> = "%identity"

let createContext = (): React.Context.t<option<'a>> =>
  contextMaker == None ? withoutContext(Object.make()) : React.createContext(None)

let statusContext: React.Context.t<option<status>> = createContext()
let errorsContext: React.Context.t<option<array<fieldError>>> = createContext()

module StatusProvider = {
  let make = React.Context.provider(statusContext)
}

module ErrorsProvider = {
  let make = React.Context.provider(errorsContext)
}

// Status of the whole form, readable from any level without knowing its type. Renders again when the
// status changes, not at every keystroke.
let useStatus = () => useInProviderExn(statusContext)

// Visible errors of the whole form, in the order of the rules
let useErrors = () => useInProviderExn(errorsContext)

let visibleErrors = (store: Store.t) =>
  store.errors
  ->Dict.toArray
  ->Array.filter(((name, _)) => name != "" && store->Store.isShown(name))
  ->Array.map(((name, message)) => {name, message})

// Draws a field. Being memoized, it only calls `render` again when the field or `render` changed.
type fieldProps<'value> = {
  field: fieldInterface<'value>,
  render: fieldInterface<'value> => React.element,
}

let memoField = React.memo(React.component(({field, render}: fieldProps<unknown>) => render(field)))

external fieldOf: React.component<fieldProps<unknown>> => React.component<fieldProps<'value>> =
  "%identity"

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
  } else if Equal.isPlain(after) {
    store->Store.hideContent(path)
  } else {
    store
  }

module Make = (Config: Config) => {
  module Rule = Rule

  type rec anyField = Field(Config.field<'a>): anyField

  type api = {
    scope: scope<Config.state>,
    // As everything in React, they are the ones of the last render
    values: Config.state,
    // The next three are about the whole form, also in a nested one
    formState: formState,
    isDirty: bool,
    errors: array<fieldError>,
    getFieldError: 'a. Config.field<'a> => option<string>,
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

  let formContext: React.Context.t<option<api>> = createContext()

  module Context = {
    let make = React.Context.provider(formContext)
  }

  module Provider = {
    @react.component
    let make = (~value: api, ~children) =>
      <StatusProvider value={Some(value.scope.root.status)}>
        <ErrorsProvider value={Some(value.scope.root.errors)}>
          <Context value={Some(value)}> {children} </Context>
        </ErrorsProvider>
      </StatusProvider>
  }

  // The closest form of this type. Renders again when the form changes.
  let useFormExn = () => useInProviderExn(formContext)

  let pathIn = (store, path, field) => store->Store.resolve(path, segmentsOf(field))

  // Writes a field: `forget` updates what is known about its previous content
  let changeWith = ({path, update, root: {validationStrategy}}: scope<_>, field, fn, forget) =>
    update((values, store) => {
      let before = Config.get(values, field)
      let after = fn(before)
      let ownPath = store->pathIn(path, field)
      let store = store->forget(ownPath, before, after)->Store.dropGiven(ownPath)
      (
        Config.set(values, field, after),
        switch validationStrategy {
        | OnChange => store->Store.showOnly(ownPath)
        | OnDemand => store
        },
      )
    })

  let change = (scope, field, fn) => scope->changeWith(field, fn, forgetReplaced)

  let showFields = ({path, update}: scope<_>, fields) =>
    update((values, store) => (
      values,
      fields->Array.reduce(store, (store, Field(field)) =>
        store->Store.show(store->pathIn(path, field))
      ),
    ))

  let useField = field => {
    let {scope, getFieldError} = useFormExn()
    let {path, update, root: {store, validationStrategy}} = scope

    let name = store->pathIn(path, field)
    let value = Config.get(scope.value, field)
    let error = getFieldError(field)

    // `TagsAt(0)` is a new object each time: compare what it stands for
    let position = Store.empty->pathIn("", field)
    let (handleChange, validate) = React.useMemo4(
      () => (value => scope->change(field, _ => value), () => scope->showFields([Field(field)])),
      (path, update, validationStrategy, position),
    )

    React.useMemo5(
      () => {name, value, error, handleChange, validate},
      (name, value, error, handleChange, validate),
    )
  }

  module Field = {
    @react.component
    let make = (~field: Config.field<'a>, ~render: fieldInterface<'a> => React.element) =>
      React.createElement(fieldOf(memoField), {field: useField(field), render})
  }

  let itemKeysOf = ({path, value, root}: scope<Config.state>, field: Config.field<array<'a>>) =>
    root.store->Store.keysOf(
      root.store->pathIn(path, field),
      ~length=Config.get(value, field)->Array.length,
    )

  // React keys of the items of an array, stable when it changes. For an array of plain values, such
  // as strings; `nestedArrayField` takes care of an array of forms.
  let useItemKeys = field => useFormExn().scope->itemKeysOf(field)

  // The api is the same at every level: only the window changes
  let makeApi = (scope: scope<Config.state>): api => {
    let {path, value, update, root} = scope
    let {store} = root
    let pathOf = field => store->pathIn(path, field)

    let keepItems = (field, isKept) =>
      scope->changeWith(
        field,
        items => items->Array.filterWithIndex(isKept),
        (store, path, before, _) =>
          store->Store.keepItems(path, ~length=before->Array.length, index =>
            before->Array.get(index)->Option.mapOr(false, item => isKept(item, index))
          ),
      )

    {
      scope,
      values: value,
      formState: root.status.formState,
      isDirty: root.status.isDirty,
      errors: root.errors,
      getFieldError: field => store->Store.shownError(pathOf(field)),
      handleChange: (field, value) => scope->change(field, _ => value),
      arrayPush: (field, entry) => scope->change(field, items => items->Array.concat([entry])),
      arrayUpdateByIndex: (~field, ~index, value) =>
        scope->change(field, items =>
          items->Array.mapWithIndex((current, i) => i == index ? value : current)
        ),
      arrayRemoveBy: (field, predicate) => keepItems(field, (item, _) => !predicate(item)),
      arrayRemoveByIndex: (field, index) => keepItems(field, (_, i) => i != index),
      validateField: field => scope->showFields([Field(field)]),
      validateFields: fields => {
        scope->showFields(fields)
        !(fields->Array.some((Field(field)) => store->Store.hasErrors(pathOf(field))))
      },
      // For a form in steps: checks the current step without flagging the fields of the next ones
      validateExcept: excluded => {
        let pathsIn = store => excluded->Array.map((Field(field)) => store->pathIn(path, field))
        update((values, store) => (values, store->Store.showExcept(path, store->pathsIn)))
        !(store->Store.hasErrors(path, ~except=store->pathsIn))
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

  let useApi = ({path, value, update, root} as scope) =>
    React.useMemo4(() => makeApi(scope), (path, value, update, root))

  let nested: nested<Config.state> = React.component(({scope, children}) =>
    <Context value={Some(useApi(scope))}> {children} </Context>
  )

  // Writes a part of the values through the window that contains it
  let narrow = (update, ~get, ~set) =>
    fn =>
      update((values, store) =>
        switch get(values, store) {
        | None => (values, store)
        | Some(value) =>
          let (value, changed) = fn(value, store)
          (set(values, store, value), changed)
        }
      )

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
      let {path, value, update, root} = useFormExn().scope
      let update = React.useMemo1(
        () =>
          update->narrow(
            ~get=(values, _) => get(Config.get(values, field)),
            ~set=(values, _, value) => Config.set(values, field, set(value)),
          ),
        [update],
      )

      switch get(Config.get(value, field)) {
      | None => React.null
      | Some(value) =>
        let scope = {path: root.store->pathIn(path, field), value, update, root}
        React.createElement(nested, {scope, children})
      }
    })

  let nestedField = (field: Config.field<'value>, nested) =>
    nestedCaseField(field, ~get=value => Some(value), ~set=value => value, nested)

  let nestedOptionField = (field: Config.field<option<'value>>, nested) =>
    nestedCaseField(field, ~get=value => value, ~set=value => Some(value), nested)

  type itemProps<'value> = {
    // The one of the array, and of the form that holds it
    path: string,
    update: ((Config.state, Store.t) => (Config.state, Store.t)) => unit,
    root: root,
    value: 'value,
    itemKey: string,
    index: int,
    children: (~index: int) => React.element,
  }

  let nestedArrayField = (
    field: Config.field<array<'value>>,
    nested: nested<'value>,
  ): React.component<itemChildren> => {
    let item = React.component((
      {path, update, root, value, itemKey, index, children}: itemProps<'value>,
    ) => {
      // The index may have changed since the last render, the key never does
      let update = React.useMemo3(() => {
        let indexIn = (store, items) =>
          store->Store.keysOf(path, ~length=items->Array.length)->Array.indexOf(itemKey)

        update->narrow(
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
      }, (path, update, itemKey))

      // The same element as long as nothing asks for another one: only what reads the form renders
      let children = React.useMemo2(() => children(~index), (children, index))

      let scope = {path: Store.join(path, itemKey), value, update, root}
      React.createElement(nested, {scope, children})
    })

    // A change in an item leaves the other ones alone
    let item = React.memo(item)

    React.component(({children}: itemChildren) => {
      let {path, update, root, value} as scope = useFormExn().scope
      let keys = scope->itemKeysOf(field)
      let path = root.store->pathIn(path, field)

      Config.get(value, field)
      ->Array.mapWithIndex((value, index) => {
        let itemKey = keys->Array.getUnsafe(index)
        let props = {path, update, root, value, itemKey, index, children}
        React.jsxKeyed(item, props, ~key=itemKey, ())
      })
      ->React.array
    })
  }

  type snapshot = {
    values: Config.state,
    // Last values known to the server: what `resetForm` restores
    saved: Config.state,
    store: Store.t,
    // Both are read from `store`
    status: status,
    errors: array<fieldError>,
  }

  type action =
    | Write((Config.state, Store.t) => (Config.state, Store.t))
    | Submit
    | Answer(Config.state, answer)
    // The component left while the request was pending
    | Cancelled
    | Reset
    | Restart

  let withErrors = ({values, store} as state, parse) => {
    ...state,
    store: store->Store.withIssues(
      switch parse(values) {
      | Ok(_) => []
      | Error(issues) => issues
      },
    ),
  }

  let withFormState = ({store} as state, formState) => {...state, store: {...store, formState}}

  // Most changes leave the errors and the status as they were. Keeping the previous objects tells the
  // memoized components that nothing changed for them.
  let publish = (state, ~previous) => {
    let store = Equal.keep(state.store, ~previous=previous.store)
    {
      ...state,
      store,
      status: Equal.keep(
        {formState: store.formState, isDirty: store.isDirty},
        ~previous=previous.status,
      ),
      errors: Equal.keep(visibleErrors(store), ~previous=previous.errors),
    }
  }

  let start = (values, parse) =>
    {
      values,
      saved: values,
      store: Store.empty,
      status: {formState: Pristine, isDirty: false},
      errors: [],
    }->withErrors(parse)

  let rootOf = ({store, status, errors}, ~send, ~validationStrategy) => {
    store,
    status,
    errors,
    validationStrategy,
    submit: () => send(Submit),
    resetForm: () => send(Reset),
    restart: () => send(Restart),
  }

  // `parse` converts the input, and `onSubmit` receives its result.
  //
  // `onSubmit` is a side effect: it starts the work, answers with `send(Saved)`,
  // `send(Refused(…))` or `send(Failed(…))`, and may return a function that cancels the work. ReForm
  // calls it when the form is reset or leaves the page. Until the answer, the form is `Submitting`
  // and ignores further submits. With async/await: `~onSubmit=Form.promise(async values => …)`.
  //
  // `onSubmitFail` runs when a rule refuses the input.
  let useForm = (
    ~initialState,
    ~parse: Rule.t<Config.state, 'output>,
    ~onSubmit: submission<'output> => option<unit => unit>,
    ~onSubmitFail=(_: api) => (),
    ~validationStrategy=OnDemand,
  ): api => {
    // Forgets the pending submit, and cancels its work. Only used by side effects.
    let pending = React.useRef(() => ())

    let formOf = ({state, send}: ReactUpdate.self<action, snapshot>) =>
      makeApi({
        path: "",
        value: state.values,
        update: fn => send(Write(fn)),
        root: state->rootOf(~send, ~validationStrategy),
      })

    let runSubmit = (output, values, {send} as self: ReactUpdate.self<action, snapshot>) => {
      let isOver = ref(false)
      let cancel = ref(None)

      let answer = answer =>
        if !isOver.contents {
          isOver := true
          send(Answer(values, answer))
        }

      let stop = () =>
        if !isOver.contents {
          isOver := true
          cancel.contents->Option.forEach(cancel => cancel())
        }

      pending.current = stop

      switch onSubmit({output, form: formOf(self), send: answer}) {
      | cancelWork => cancel := cancelWork
      | exception error =>
        Console.error(error)
        answer(Refused([]))
      }

      // Without a function to cancel it, the work goes on
      cancel.contents->Option.map(_ =>
        () =>
          if !isOver.contents {
            stop()
            send(Cancelled)
          }
      )
    }

    let cancelPending = _ => {
      pending.current()
      None
    }

    let reducer = ({values, saved, store} as state, action): ReactUpdate.update<
      action,
      snapshot,
    > => {
      let isSubmitting = store.formState == Submitting

      switch action {
      | Write(fn) =>
        let (next, store) = fn(values, store)
        let {store} as state = {...state, values: next, store}->withErrors(parse)
        Update({
          ...state,
          store: store->Store.settle(
            ~isDirty=!Equal.isEqual(next, saved),
            ~isChanged=next !== values,
          ),
        })

      | Submit if isSubmitting => NoUpdate

      | Submit =>
        let store = {...store, given: dict{}}->Store.show("")

        switch parse(values) {
        | Ok(output) =>
          UpdateWithSideEffects(
            {...state, store: {...store, errors: dict{}, formState: Submitting}},
            self => runSubmit(output, values, self),
          )

        | Error(issues) =>
          // An error of the whole form has no field to be shown on
          let formState = switch issues->Array.find(({path}) => path->Array.isEmpty) {
          | Some({message}) => SubmitFailed(Some(message))
          | None => Errored
          }
          UpdateWithSideEffects(
            {...state, store}->withErrors(parse)->withFormState(formState),
            self => {
              onSubmitFail(formOf(self))
              None
            },
          )
        }

      // The form was reset meanwhile
      | Answer(_) | Cancelled if !isSubmitting => NoUpdate

      | Answer(sent, Saved) =>
        // What changed while sending is not saved
        let isDirty = !Equal.isEqual(values, sent)
        Update({
          ...state,
          saved: sent,
          store: {...store, isDirty, formState: isDirty ? Dirty : Valid},
        })

      | Answer(_, Refused(issues)) =>
        let (store, whole) = store->Store.give("", issues)
        let isOnFields = whole == None && !(issues->Array.isEmpty)
        Update(
          {...state, store}
          ->withErrors(parse)
          ->withFormState(isOnFields ? Errored : SubmitFailed(whole)),
        )

      | Answer(_, Failed(message)) => Update(state->withFormState(SubmitFailed(Some(message))))

      | Cancelled =>
        Update(state->withErrors(parse)->withFormState(store.isDirty ? Dirty : Pristine))

      | Reset => UpdateWithSideEffects(start(saved, parse), cancelPending)
      | Restart => UpdateWithSideEffects(start(values, parse), cancelPending)
      }
    }

    let (state, send) = ReactUpdate.useReducerWithMapState(
      (state, action) =>
        switch reducer(state, action) {
        | Update(next) => Update(next->publish(~previous=state))
        | UpdateWithSideEffects(next, sideEffect) =>
          UpdateWithSideEffects(next->publish(~previous=state), sideEffect)
        | (NoUpdate | SideEffects(_)) as update => update
        },
      () => start(initialState, parse),
    )

    let update = React.useCallback1(fn => send(Write(fn)), [send])

    let root = React.useMemo3(
      () => state->rootOf(~send, ~validationStrategy),
      (state.store, send, validationStrategy),
    )

    useApi({path: "", value: state.values, update, root})
  }
}
