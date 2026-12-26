@@warning("-45")
open ReSchema
open ReactUpdate

module Helpers = ReForm__Helpers

module type Config = Lenses

type schemaValidationState = fieldState

type fieldState =
  | Pristine
  | Valid
  | NestedErrors(array<ReSchema.childFieldError>)
  | Error(string)

type formState =
  | Dirty
  | Submitting
  | Pristine
  | Errored
  | SubmitFailed(option<string>)
  | Valid

type validationStrategy =
  | OnChange
  | OnDemand

type nestedProps<'value, 'schema> = {
  value: 'value,
  onChange: 'value => unit,
  schema?: 'schema,
  validationStrategy?: validationStrategy,
  i18n?: ReSchemaI18n.t,
  formState?: formState,
  children: React.element,
}

module Make = (Config: Config) => {
  module ReSchema = ReSchema.Make(Config)
  module Validation = ReSchema.Validation

  type formState = formState
  type validationStrategy = validationStrategy

  type rec action =
    | ValidateField(ReSchema.field)
    | ValidateForm(bool)
    | TrySubmit
    | Submit
    | SetFieldsState(array<(ReSchema.field, fieldState)>)
    | FieldChangeValue(Config.field<'a>, 'a): action
    | FieldChangeValueWithCallback(Config.field<'a>, 'a => 'a): action
    | FieldArrayAdd(Config.field<array<'a>>, 'a): action
    | FieldArrayUpdateByIndex(Config.field<array<'a>>, 'a, int): action
    | FieldArrayRemove(Config.field<array<'a>>, int): action
    | FieldArrayRemoveBy(Config.field<array<'a>>, 'a => bool): action
    | SetFormState(formState)
    | ResetForm
    | SetValues(Config.state => Config.state)
    | SetFieldValue(Config.field<'a>, 'a): action
    | RaiseSubmitFailed(option<string>)

  type form = {
    formState: formState,
    values: Config.state,
    fieldsState: array<(ReSchema.field, fieldState)>,
  }

  type api = {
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
    submit: unit => unit,
    resetForm: unit => unit,
    setValues: (Config.state => Config.state) => unit,
    setFieldValue: 'a. (Config.field<'a>, 'a, ~shouldValidate: bool=?, unit) => unit,
    validateField: 'a. Config.field<'a> => unit,
    validateForm: unit => unit,
    validateFields: array<ReSchema.field> => array<fieldState>,
    raiseSubmitFailed: option<string> => unit,
  }

  type onSubmitAPI = {
    send: action => unit,
    state: form,
    raiseSubmitFailed: option<string> => unit,
  }

  type fieldInterface<'value> = {
    handleChange: 'value => unit,
    error: option<string>,
    state: fieldState,
    validate: unit => unit,
    value: 'value,
  }

  let getInitialFieldsState = (schema: Validation.schema) =>
    schema->Array.map(validator => (ReSchema.fieldOfValidator(validator), (Pristine: fieldState)))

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

  let schemaFieldState = (result: option<(ReSchema.field, schemaValidationState)>): fieldState =>
    switch result {
    | None => Valid
    | Some((_, Error(message))) => Error(message)
    | Some((_, NestedErrors(errors))) => NestedErrors(errors)
    | Some((_, Valid)) => Valid
    }

  let lookupFieldState = (fieldsState, field) =>
    fieldsState
    ->Array.find(((nameField, _)) => nameField == field)
    ->Option.mapOr((Pristine: fieldState), ((_, nameFieldState)) => nameFieldState)

  let lookupFieldError = (fieldsState, field) =>
    switch lookupFieldState(fieldsState, field) {
    | Error(error) => Some(error)
    | NestedErrors(_)
    | Pristine
    | Valid =>
      None
    }

  let lookupNestedFieldError = (fieldsState, field, index) =>
    switch lookupFieldState(fieldsState, field) {
    | NestedErrors(errors) =>
      switch errors->Array.get(index) {
      | None => None
      | Some(error) => Some(error.error)
      }
    | Pristine
    | Valid
    | Error(_) =>
      None
    }

  let updateArray = (values, field, fn) => Config.set(values, field, fn(Config.get(values, field)))

  let applyValidateFields = (~fields, ~fieldsState, ~values, ~i18n, schema) => {
    let fieldsValidated = ReSchema.validateFields(~fields, ~values, ~i18n, schema)

    let newFieldsState = []->Array.concatMany(
      Array.map(fieldsState, fieldStateItem => {
        let (field, _) = fieldStateItem

        if Array.some(fields, fieldItem => fieldItem == field) {
          let newFieldState =
            fieldsValidated->Array.find(fieldStateValidated =>
              Option.map(fieldStateValidated, ((item, _)) => item) == Some(field)
            )

          newFieldState
          ->Option.getOr(None)
          ->Option.mapOr([], ((_, newFieldStateValidated)) =>
            switch newFieldStateValidated {
            | Valid => [(field, (Valid: fieldState))]
            | Error(message) => [(field, Error(message))]
            | NestedErrors(message) => [(field, NestedErrors(message))]
            }
          )
        } else {
          [fieldStateItem]
        }
      }),
    )

    let selected =
      newFieldsState->Array.filterMap(((field, fieldState)) =>
        Array.some(fields, fieldItem => fieldItem == field) ? Some(fieldState) : None
      )

    (newFieldsState, selected)
  }

  let useView = (
    ~value: Config.state,
    ~onChange: Config.state => unit,
    ~schema: Validation.schema,
    ~i18n=ReSchemaI18n.default,
    ~validationStrategy=OnDemand,
    ~formState as parentFormState=?,
  ) => {
    let (fieldsState, setFieldsState) = React.useState(() => getInitialFieldsState(schema))
    let (localFormState, setLocalFormState) = React.useState((): formState => Pristine)

    let markDirty = () => setLocalFormState(formState => formState == Errored ? Errored : Dirty)

    let applyFieldValidation = (field, values) => {
      let newFieldState = schemaFieldState(ReSchema.validateOne(~field, ~values, ~i18n, schema))
      setFieldsState(fieldsState =>
        fieldsState
        ->Array.filter(((currentField, _)) => currentField != field)
        ->Array.concat([(field, newFieldState)])
      )
    }

    let validateFormValues = values => {
      switch ReSchema.validate(~i18n, values, schema) {
      | Valid =>
        setFieldsState(fieldsState =>
          fieldsState->Array.map(((field, _)) => (field, (Valid: fieldState)))
        )
        setLocalFormState(_ => Valid)
      | Errors(erroredFields) =>
        setFieldsState(_ =>
          erroredFields->Array.map(((field, errorMsg)) => (field, Error(errorMsg)))
        )
        setLocalFormState(_ => Errored)
      }
    }

    React.useEffect1(() => {
      switch parentFormState {
      | Some(Errored)
      | Some(SubmitFailed(_)) =>
        validateFormValues(value)
      | Some(Dirty | Submitting | Pristine | Valid)
      | None => ()
      }
      None
    }, [parentFormState])

    let maybeValidateOnChange = (field, values) =>
      switch validationStrategy {
      | OnChange => applyFieldValidation(field, values)
      | OnDemand => ()
      }

    let handleChange = (field, newValue) => {
      let next = Config.set(value, field, newValue)
      onChange(next)
      markDirty()
      maybeValidateOnChange(Field(field), next)
    }

    let handleChangeWithCallback = (field, updateFn) => {
      let next = Config.set(value, field, updateFn(Config.get(value, field)))
      onChange(next)
      markDirty()
      maybeValidateOnChange(Field(field), next)
    }

    let validateFields = (fields: array<ReSchema.field>) => {
      let (newFieldsState, selected) = applyValidateFields(
        ~fields,
        ~fieldsState,
        ~values=value,
        ~i18n,
        schema,
      )
      setFieldsState(_ => newFieldsState)
      selected
    }

    let formState = localFormState
    let state: form = {
      formState,
      values: value,
      fieldsState,
    }

    let interface: api = {
      state,
      formState,
      validationStrategy,
      fieldsState,
      values: value,
      isSubmitting: formState == Submitting,
      isDirty: formState == Dirty,
      isPristine: formState == Pristine,
      submit: () => (),
      resetForm: () => (),
      setValues: fn => onChange(fn(value)),
      setFieldValue: (field, newValue, ~shouldValidate=true, ()) => {
        let next = Config.set(value, field, newValue)
        onChange(next)
        if shouldValidate {
          applyFieldValidation(Field(field), next)
        }
      },
      getFieldState: field => lookupFieldState(fieldsState, Field(field)),
      getFieldError: field => lookupFieldError(fieldsState, Field(field)),
      getNestedFieldError: (field, index) =>
        lookupNestedFieldError(fieldsState, Field(field), index),
      handleChange,
      handleChangeWithCallback,
      arrayPush: (field, entry) =>
        onChange(updateArray(value, field, arr => Array.concat(arr, [entry]))),
      arrayUpdateByIndex: (~field, ~index, newValue) =>
        onChange(
          updateArray(value, field, arr =>
            arr->Array.mapWithIndex((currentValue, i) => i == index ? newValue : currentValue)
          ),
        ),
      arrayRemoveBy: (field, predicate) =>
        onChange(updateArray(value, field, arr => arr->Array.filter(entry => !predicate(entry)))),
      arrayRemoveByIndex: (field, index) =>
        onChange(
          updateArray(value, field, arr => arr->Array.filterWithIndex((_, i) => i != index)),
        ),
      validateField: field => applyFieldValidation(Field(field), value),
      validateForm: () => validateFormValues(value),
      validateFields,
      raiseSubmitFailed: error => setLocalFormState(_ => SubmitFailed(error)),
    }

    interface
  }

  module MakeNested = (
    Schema: {
      let schema: Validation.schema
    },
  ) => {
    @react.componentWithProps
    let make = (props: nestedProps<Config.state, Validation.schema>) => {
      let schema = props.schema->Option.getOr(Schema.schema)
      let validationStrategy = props.validationStrategy->Option.getOr(OnDemand)
      let i18n = props.i18n->Option.getOr(ReSchemaI18n.default)
      let api = useView(
        ~value=props.value,
        ~onChange=props.onChange,
        ~schema,
        ~validationStrategy,
        ~i18n,
        ~formState=?props.formState,
      )

      <Provider value=api> {props.children} </Provider>
    }
  }

  module NestedField = {
    @react.component
    let make = (
      ~field: Config.field<'value>,
      ~nested: React.component<nestedProps<'value, 'schema>>,
      ~schema=?,
      ~validationStrategy=?,
      ~children: React.element,
    ) => {
      let reform = useFormExn()
      React.createElement(
        nested,
        {
          value: Config.get(reform.values, field),
          onChange: reform.handleChange(field, ...),
          ?schema,
          validationStrategy: validationStrategy->Option.getOr(reform.validationStrategy),
          formState: reform.formState,
          children,
        },
      )
    }
  }

  module NestedOptionField = {
    @react.component
    let make = (
      ~field: Config.field<option<'value>>,
      ~nested: React.component<nestedProps<'value, 'schema>>,
      ~schema=?,
      ~validationStrategy=?,
      ~children: React.element,
    ) => {
      let reform = useFormExn()
      switch Config.get(reform.values, field) {
      | None => React.null
      | Some(value) =>
        React.createElement(
          nested,
          {
            value,
            onChange: value => reform.handleChange(field, Some(value)),
            ?schema,
            validationStrategy: validationStrategy->Option.getOr(reform.validationStrategy),
            formState: reform.formState,
            children,
          },
        )
      }
    }
  }

  module NestedArray = {
    @react.component
    let make = (
      ~field: Config.field<array<'value>>,
      ~nested: React.component<nestedProps<'value, 'schema>>,
      ~schema=?,
      ~validationStrategy=?,
      ~children: (~index: int) => React.element,
    ) => {
      let reform = useFormExn()
      Config.get(reform.values, field)
      ->Array.mapWithIndex((item, index) =>
        <React.Fragment key={index->Int.toString}>
          {React.createElement(
            nested,
            {
              value: item,
              onChange: value =>
                reform.handleChangeWithCallback(field, items =>
                  items->Array.mapWithIndex((current, i) => i == index ? value : current)
                ),
              ?schema,
              validationStrategy: validationStrategy->Option.getOr(reform.validationStrategy),
              formState: reform.formState,
              children: children(~index),
            },
          )}
        </React.Fragment>
      )
      ->React.array
    }
  }

  let use = (
    ~initialState,
    ~schema: Validation.schema,
    ~onSubmit: onSubmitAPI => unit,
    ~onSubmitFail=ignore,
    ~i18n=ReSchemaI18n.default,
    ~validationStrategy=OnDemand,
  ) => {
    let (state, send) = ReactUpdate.useReducer(
      (state: form, action) =>
        switch action {
        | Submit =>
          UpdateWithSideEffects(
            {...state, formState: Submitting},
            self => {
              onSubmit({
                send: self.send,
                state: self.state,
                raiseSubmitFailed: error => self.send(RaiseSubmitFailed(error)),
              })
              None
            },
          )
        | TrySubmit =>
          SideEffects(
            self => {
              self.send(ValidateForm(true))
              None
            },
          )
        | SetFieldsState(fieldsState) => Update({...state, fieldsState})
        | ValidateField(field) =>
          SideEffects(
            self => {
              let newFieldState = schemaFieldState(
                ReSchema.validateOne(~field, ~values=self.state.values, ~i18n, schema),
              )

              let newFieldsState =
                state.fieldsState
                ->Array.filter(((value, _)) => value != field)
                ->Array.concat([(field, newFieldState)])

              self.send(SetFieldsState(newFieldsState))
              None
            },
          )
        | ValidateForm(submit) =>
          SideEffects(
            self => {
              let recordState = ReSchema.validate(~i18n, self.state.values, schema)

              switch recordState {
              | Valid => {
                  let newFieldsState: array<(ReSchema.field, fieldState)> =
                    self.state.fieldsState->Array.map(((field, _)) => (field, (Valid: fieldState)))
                  self.send(SetFieldsState(newFieldsState))
                  submit ? self.send(Submit) : ()
                  self.send(SetFormState(Valid))
                }
              | Errors(erroredFields) =>
                let newFieldsState: array<(ReSchema.field, fieldState)> =
                  erroredFields->Array.map(((field, errorMsg)) => (field, Error(errorMsg)))
                self.send(SetFieldsState(newFieldsState))
                submit
                  ? onSubmitFail({
                      send: self.send,
                      state: {
                        ...self.state,
                        fieldsState: newFieldsState,
                      },
                      raiseSubmitFailed: error => self.send(RaiseSubmitFailed(error)),
                    })
                  : ()
                self.send(SetFormState(Errored))
              }
              None
            },
          )
        | FieldChangeValue(field, value) =>
          UpdateWithSideEffects(
            {
              ...state,
              formState: state.formState == Errored ? Errored : Dirty,
              values: Config.set(state.values, field, value),
            },
            self => {
              switch validationStrategy {
              | OnChange => self.send(ValidateField(Field(field)))
              | OnDemand => ()
              }
              None
            },
          )
        | FieldChangeValueWithCallback(field, updateFn) =>
          let oldValue = Config.get(state.values, field)
          UpdateWithSideEffects(
            {
              ...state,
              formState: state.formState == Errored ? Errored : Dirty,
              values: Config.set(state.values, field, updateFn(oldValue)),
            },
            self => {
              switch validationStrategy {
              | OnChange => self.send(ValidateField(Field(field)))
              | OnDemand => ()
              }
              None
            },
          )
        | FieldArrayAdd(field, entry) =>
          Update({
            ...state,
            values: updateArray(state.values, field, arr => Array.concat(arr, [entry])),
          })
        | FieldArrayRemove(field, index) =>
          Update({
            ...state,
            values: updateArray(state.values, field, arr =>
              arr->Array.filterWithIndex((_, i) => i != index)
            ),
          })
        | FieldArrayRemoveBy(field, predicate) =>
          Update({
            ...state,
            values: updateArray(state.values, field, arr =>
              arr->Array.filter(entry => !predicate(entry))
            ),
          })
        | FieldArrayUpdateByIndex(field, value, index) =>
          Update({
            ...state,
            values: updateArray(state.values, field, arr =>
              arr->Array.mapWithIndex((currentValue, i) => i == index ? value : currentValue)
            ),
          })
        | SetFormState(newState) => Update({...state, formState: newState})
        | ResetForm =>
          Update({
            fieldsState: getInitialFieldsState(schema),
            values: initialState,
            formState: Pristine,
          })
        | SetValues(fn) => Update({...state, values: fn(state.values)})
        | SetFieldValue(field, value) =>
          Update({...state, values: Config.set(state.values, field, value)})
        | RaiseSubmitFailed(err) => Update({...state, formState: SubmitFailed(err)})
        },
      {
        fieldsState: getInitialFieldsState(schema),
        values: initialState,
        formState: Pristine,
      },
    )

    let validateFields = (fields: array<ReSchema.field>) => {
      let (newFieldsState, selected) = applyValidateFields(
        ~fields,
        ~fieldsState=state.fieldsState,
        ~values=state.values,
        ~i18n,
        schema,
      )
      send(SetFieldsState(newFieldsState))
      selected
    }

    let raiseSubmitFailed = error => send(RaiseSubmitFailed(error))

    let interface: api = {
      state,
      formState: state.formState,
      validationStrategy,
      fieldsState: state.fieldsState,
      values: state.values,
      isSubmitting: state.formState == Submitting,
      isDirty: state.formState == Dirty,
      isPristine: state.formState == Pristine,
      submit: () => send(TrySubmit),
      resetForm: () => send(ResetForm),
      setValues: fn => send(SetValues(fn)),
      setFieldValue: (field, value, ~shouldValidate=true, ()) =>
        shouldValidate ? send(FieldChangeValue(field, value)) : send(SetFieldValue(field, value)),
      getFieldState: field => lookupFieldState(state.fieldsState, Field(field)),
      getFieldError: field => lookupFieldError(state.fieldsState, Field(field)),
      getNestedFieldError: (field, index) =>
        lookupNestedFieldError(state.fieldsState, Field(field), index),
      handleChange: (field, value) => send(FieldChangeValue(field, value)),
      handleChangeWithCallback: (field, updateFn) =>
        send(FieldChangeValueWithCallback(field, updateFn)),
      arrayPush: (field, value) => send(FieldArrayAdd(field, value)),
      arrayUpdateByIndex: (~field, ~index, value) =>
        send(FieldArrayUpdateByIndex(field, value, index)),
      arrayRemoveBy: (field, predicate) => send(FieldArrayRemoveBy(field, predicate)),
      arrayRemoveByIndex: (field, index) => send(FieldArrayRemove(field, index)),
      validateField: field => send(ValidateField(Field(field))),
      validateForm: () => send(ValidateForm(false)),
      validateFields,
      raiseSubmitFailed,
    }

    interface
  }
}
