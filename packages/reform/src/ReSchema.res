module type Lenses = {
  @@uncurried.swap
  type field<'a>
  type state
  let get: (state, field<'a>) => 'a
  let set: (state, field<'a>, 'a) => state
}

// Path of a nested value, relative to the field that contains it
type segment =
  | Name(string)
  | Index(int)

type path = array<segment>

type childFieldError = {
  path: path,
  error: string,
}

type fieldState =
  | Valid
  | NestedErrors(array<childFieldError>)
  | Error(string)

// Result of a rule at a given place: `None` means valid
type pathState = {
  path: path,
  error: option<string>,
}

type recordValidationState<'a> =
  | Valid
  | Errors(array<('a, string)>)

module Make = (Lenses: Lenses) => {
  type rec field = Field(Lenses.field<'a>): field

  // A constructor without argument compiles to its name: `Title` is "Title"
  external lensName: Lenses.field<'a> => string = "%identity"

  let fieldName = field =>
    switch field {
    | Field(field) => lensName(field)
    }

  module Validation = {
    type rec t =
      | Email({field: Lenses.field<string>, error: option<string>}): t
      | NoValidation({field: Lenses.field<'a>}): t
      | StringNonEmpty({field: Lenses.field<string>, error: option<string>}): t
      | StringRegExp({field: Lenses.field<string>, matches: string, error: option<string>}): t
      | StringMin({field: Lenses.field<string>, min: int, error: option<string>}): t
      | StringMax({field: Lenses.field<string>, max: int, error: option<string>}): t
      | IntMin({field: Lenses.field<int>, min: int, error: option<string>}): t
      | IntMax({field: Lenses.field<int>, max: int, error: option<string>}): t
      | FloatMin({field: Lenses.field<float>, min: float, error: option<string>}): t
      | FloatMax({field: Lenses.field<float>, max: float, error: option<string>}): t
      | Custom({field: Lenses.field<'a>, predicate: Lenses.state => fieldState}): t
      | True({field: Lenses.field<bool>, error: option<string>}): t
      | False({field: Lenses.field<bool>, error: option<string>}): t
      | Nested({
          field: Lenses.field<'a>,
          error: option<string>,
          check: (~i18n: ReSchemaI18n.t, 'a) => array<pathState>,
        }): t

    type schema = array<t>

    type nestedCheck<'value, 'schema> = (
      ~i18n: ReSchemaI18n.t=?,
      'value,
      'schema,
    ) => array<pathState>

    let schema = validations => Array.concatMany([], validations)

    let mergeValidators = validations => {
      validations->Array.reduce([], (rules, (rule, apply)) =>
        switch rule {
        | None => rules
        | Some(rule) => rules->Array.concat([rule->apply])
        }
      )
    }

    let custom = (predicate, field) => [Custom({field, predicate})]

    // Validates a part of the field when it exists, such as the case of a variant.
    // `error` is added on the field itself when its content is invalid.
    let nestedCase = (
      ~error=?,
      ~schema,
      ~validate: nestedCheck<'value, 'schema>,
      ~get: 'a => option<'value>,
      field,
    ) => [
      Nested({
        field,
        error,
        check: (~i18n, value) =>
          switch get(value) {
          | None => []
          | Some(value) => validate(~i18n, value, schema)
          },
      }),
    ]

    let nested = (~error=?, ~schema, ~validate, field) =>
      nestedCase(~error?, ~schema, ~validate, ~get=value => Some(value), field)

    let nestedOption = (~error=?, ~schema, ~validate, field) =>
      nestedCase(~error?, ~schema, ~validate, ~get=value => value, field)

    let nestedArray = (~error=?, ~schema, ~validate: nestedCheck<'value, 'schema>, field) => [
      Nested({
        field,
        error,
        check: (~i18n, items) =>
          items->Array.flatMapWithIndex((item, index) =>
            validate(~i18n, item, schema)->Array.map(state => {
              ...state,
              path: [Index(index)]->Array.concat(state.path),
            })
          ),
      }),
    ]

    let true_ = (~error=?, field) => [True({field, error})]

    let false_ = (~error=?, field) => [False({field, error})]

    let email = (~error=?, field) => [Email({field, error})]

    let nonEmpty = (~error=?, field) => [StringNonEmpty({field, error})]

    let string = (~min=?, ~minError=?, ~max=?, ~maxError=?, field) => {
      mergeValidators([
        (
          min,
          min => StringMin({
            field,
            min,
            error: minError,
          }),
        ),
        (
          max,
          max => StringMax({
            field,
            max,
            error: maxError,
          }),
        ),
      ])
    }

    let regExp = (~error=?, ~matches, field) => [StringRegExp({field, matches, error})]

    let float = (~min=?, ~minError=?, ~max=?, ~maxError=?, field) => {
      mergeValidators([
        (
          min,
          min => FloatMin({
            field,
            min,
            error: minError,
          }),
        ),
        (
          max,
          max => FloatMax({
            field,
            max,
            error: maxError,
          }),
        ),
      ])
    }

    let int = (~min=?, ~minError=?, ~max=?, ~maxError=?, field) => {
      mergeValidators([
        (
          min,
          min => IntMin({
            field,
            min,
            error: minError,
          }),
        ),
        (
          max,
          max => IntMax({
            field,
            max,
            error: maxError,
          }),
        ),
      ])
    }
  }

  let validateField = (~validator, ~values, ~i18n: ReSchemaI18n.t): (field, fieldState) =>
    switch validator {
    | Validation.True({field, error}) =>
      let value = Lenses.get(values, field)
      (Field(field), value ? Valid : Error(error->Option.getOr(i18n.true_())))
    | Validation.False({field, error}) =>
      let value = Lenses.get(values, field)
      (Field(field), value == false ? Valid : Error(error->Option.getOr(i18n.false_())))
    | Validation.IntMin({field, min, error}) =>
      let value = Lenses.get(values, field)
      (Field(field), value >= min ? Valid : Error(error->Option.getOr(i18n.intMin(~value, ~min))))
    | Validation.IntMax({field, max, error}) =>
      let value = Lenses.get(values, field)

      (Field(field), value <= max ? Valid : Error(error->Option.getOr(i18n.intMax(~value, ~max))))
    | Validation.FloatMin({field, min, error}) =>
      let value = Lenses.get(values, field)
      (Field(field), value >= min ? Valid : Error(error->Option.getOr(i18n.floatMin(~value, ~min))))
    | Validation.FloatMax({field, max, error}) =>
      let value = Lenses.get(values, field)
      (Field(field), value <= max ? Valid : Error(error->Option.getOr(i18n.floatMax(~value, ~max))))
    | Validation.Email({field, error}) =>
      let value = Lenses.get(values, field)
      (
        Field(field),
        RegExp.test(ReSchemaRegExp.email, value)
          ? Valid
          : Error(error->Option.getOr(i18n.email(~value))),
      )
    | Validation.NoValidation({field}) => (Field(field), Valid)
    | Validation.StringNonEmpty({field, error}) =>
      let value = Lenses.get(values, field)
      (Field(field), value === "" ? Error(error->Option.getOr(i18n.stringNonEmpty(~value))) : Valid)
    | Validation.StringRegExp({field, matches, error}) =>
      let value = Lenses.get(values, field)
      (
        Field(field),
        RegExp.test(RegExp.fromString(matches), value)
          ? Valid
          : Error(error->Option.getOr(i18n.stringRegExp(~value, ~pattern=matches))),
      )
    | Validation.StringMin({field, min, error}) =>
      let value = Lenses.get(values, field)
      (
        Field(field),
        String.length(value) >= min
          ? Valid
          : Error(error->Option.getOr(i18n.stringMin(~value, ~min))),
      )
    | Validation.StringMax({field, max, error}) =>
      let value = Lenses.get(values, field)
      (
        Field(field),
        String.length(value) <= max
          ? Valid
          : Error(error->Option.getOr(i18n.stringMax(~value, ~max))),
      )
    | Validation.Custom({field, predicate}) => (Field(field), predicate(values))
    | Validation.Nested({field, error, check}) =>
      let states = check(~i18n, Lenses.get(values, field))
      let errors =
        states->Array.filterMap(({path, error}) =>
          error->Option.map((error): childFieldError => {path, error})
        )
      let own = switch error {
      | Some(error) if errors->Array.length > 0 => [({path: [], error}: childFieldError)]
      | _ => []
      }
      let all = own->Array.concat(errors)
      (Field(field), all->Array.length > 0 ? NestedErrors(all) : Valid)
    }

  let fieldOfValidator = validator =>
    switch validator {
    | Validation.False({field}) => Field(field)
    | Validation.True({field}) => Field(field)
    | Validation.IntMin({field}) => Field(field)
    | Validation.IntMax({field}) => Field(field)
    | Validation.FloatMin({field}) => Field(field)
    | Validation.FloatMax({field}) => Field(field)
    | Validation.Email({field}) => Field(field)
    | Validation.NoValidation({field}) => Field(field)
    | Validation.StringNonEmpty({field}) => Field(field)
    | Validation.StringRegExp({field}) => Field(field)
    | Validation.StringMin({field}) => Field(field)
    | Validation.StringMax({field}) => Field(field)
    | Validation.Custom({field}) => Field(field)
    | Validation.Nested({field}) => Field(field)
    }

  let schemaFields = (schema: Validation.schema) =>
    schema->Array.reduce([], (fields, validator) => {
      let field = fieldOfValidator(validator)
      fields->Array.some(other => fieldName(other) == fieldName(field))
        ? fields
        : fields->Array.concat([field])
    })

  // Applies every rule of the field. The first error wins on the field itself, and the errors of
  // its content keep their path.
  let checkField = (~i18n=ReSchemaI18n.default, field, values, schema: Validation.schema): array<
    pathState,
  > => {
    let name = fieldName(field)
    let errors =
      schema
      ->Array.filter(validator => fieldName(fieldOfValidator(validator)) == name)
      ->Array.flatMap((validator): array<childFieldError> =>
        switch validateField(~validator, ~values, ~i18n) {
        | (_, Valid) => []
        | (_, Error(error)) => [{path: [], error}]
        | (_, NestedErrors(errors)) => errors
        }
      )
    let own = errors->Array.find(({path}) => path->Array.length == 0)
    let children = errors->Array.filter(({path}) => path->Array.length > 0)

    [{path: [Name(name)], error: own->Option.map(({error}) => error)}]->Array.concat(
      children->Array.map(({path, error}) => {
        path: [Name(name)]->Array.concat(path),
        error: Some(error),
      }),
    )
  }

  let check = (~i18n=ReSchemaI18n.default, values, schema: Validation.schema) =>
    schema->schemaFields->Array.flatMap(field => checkField(~i18n, field, values, schema))

  let isValid = (states: array<pathState>) => states->Array.every(({error}) => error == None)

  let validate = (~i18n=ReSchemaI18n.default, values: Lenses.state, schema: Validation.schema) => {
    let errors =
      schema
      ->schemaFields
      ->Array.filterMap(field =>
        checkField(~i18n, field, values, schema)
        ->Array.findMap(({error}) => error)
        ->Option.map(error => (field, error))
      )

    Array.length(errors) > 0 ? Errors(errors) : Valid
  }
}
