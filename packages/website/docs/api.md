---
title: API
description: "Everything ReForm exports."
---

[Reading a type](./reading-the-examples.md#reading-a-type) helps with the signatures of this page. In short,
`~name` is an argument given by its name, `=?` means that it is optional, and `'output` is a generic.

## `ReForm.Make(Lenses)`

Creates a form for a type of values. `Lenses` is the module written by `%lenses`.

### `useForm`

```rescript nocheck
let useForm: (
  ~initialState: state,
  ~parse: Rule.t<state, 'output>,
  ~onSubmit: submission<'output> => option<unit => unit>,
  ~onSubmitFail: api => unit=?,
  ~validationStrategy: OnDemand | OnChange=?,
) => api
```

Creates the state of the form, in the component that calls it. The functions may change on every
render: the latest ones are used. `initialState` is only read once.
`parse` runs while rendering, so it must [only compute](./guides/rules.md#a-rule-only-computes).

### `submission`

What `onSubmit` receives. It returns the function that cancels the work, or `None`.

```rescript nocheck
type submission<'output> = {
  output: 'output,
  form: api,
  send: ReForm.answer => unit,
}

// In ReForm
type answer = Saved | Refused(array<Rule.issue>) | Failed(string)
```

`promise(save)` makes an `onSubmit` from a function that returns
`promise<result<unit, array<Rule.issue>>>`. See [Sending the form](./guides/sending.md).

### `api`

What `useForm` and `useFormExn` return. In a nested form, it reads and writes the nested values.
It changes with the values: in the dependencies of an effect, put what you read instead of the whole
`form`.

| | |
| --- | --- |
| `values` | the values |
| `formState`, `isDirty` | [status](./guides/sending.md#status) of the whole form |
| `errors` | visible errors of the whole form, `{name, message}` |
| `getFieldError(field)` | visible error of a field |
| `handleChange(field, value)` | changes a value |
| `arrayPush(field, item)` | adds an item at the end |
| `arrayUpdateByIndex(~field, ~index, item)` | replaces an item |
| `arrayRemoveByIndex(field, index)` | removes an item |
| `arrayRemoveBy(field, predicate)` | removes the items that match |
| `validateField(field)` | shows the error of a field |
| `validateFields([Field(a), …])` | shows the errors of these fields, `true` when there is none |
| `validateExcept([Field(a), …])` | the same for all the other fields |
| `addErrors([issue(field, message)])` | shows errors that no rule can find |
| `submit()` | checks, then sends |
| `onSubmit(event)` | the same for `<form onSubmit>` |
| `resetForm()` | back to the last saved values |
| `resetForm(~values)` | starts again from other values, which count as saved |

To reorder an array, give the new array to `handleChange`: the items keep their keys.

### Hooks and components

| | |
| --- | --- |
| `Provider` | gives the form to the components inside it |
| `Field` | `<Field field render />`, a component around `useField` |
| `useField(field)` | value, error and functions of a field, the same record until one changes |
| `useFormExn()` | the `api` of the closest form of this type |
| `useItemKeys(field)` | React keys for an array of plain values |

### Rules

| | |
| --- | --- |
| `rules(values => [On(field, rule), …])` | a rule for the whole form that returns the values unchanged |
| `parser((values, {check, rules}) => …)` | a rule for the whole form that builds something else |
| `issue(field, message)` | an error on a field |

### Nested forms

Each function returns a component. Call them once, at the top level of a module.

| | |
| --- | --- |
| `nested` | this form, to be opened by another one |
| `nestedField(field, Other.nested)` | for a record |
| `nestedOptionField(field, Other.nested)` | for an `option`, renders nothing for `None` |
| `nestedCaseField(field, ~get, ~set, Other.nested)` | for one constructor of a variant |
| `nestedArrayField(field, Other.nested)` | for an array, its children are `(~index) => …` |

## `ReForm`

| | |
| --- | --- |
| `useStatus()` | `{formState, isDirty}`, in any form |
| `useErrors()` | visible errors, in any form |
| `Rule` | [the rules](./guides/rules.md#rules-that-come-with-reform), also available as `Form.Rule` |
| `StandardSchema.rule(schema)` | a rule from a schema of [Zod, Valibot or Sury](./guides/schemas.md) |
| `Helpers.handleChange(fn, event)` | gives the text of an input event to `fn` |
| `fieldInterface<'value>` | what a [field gives to an input](./guides/components.mdx) |

## `ReForm.Rule`

```rescript nocheck
type segment = Name(string) | Index(int)
type issue = {path: array<segment>, message: string}
type t<'input, 'output> = 'input => result<'output, array<issue>>
```

`path` is empty for an error on the value itself. `Rule.under(issues, segments)` moves errors deeper:
only useful to write a rule that looks inside a value, as `Rule.array` does.

## Without the ppx

`%lenses` is a shortcut. This is what `Make` needs:

```rescript
module Lenses = {
  type state = {email: string, age: int}
  type rec field<_> =
    | Email: field<string>
    | Age: field<int>

  let get:
    type value. (state, field<value>) => value =
    (state, field) =>
      switch field {
      | Email => state.email
      | Age => state.age
      }

  let set:
    type value. (state, field<value>, value) => state =
    (state, field, value) =>
      switch field {
      | Email => {...state, email: value}
      | Age => {...state, age: value}
      }
}

module Form = ReForm.Make(Lenses)
```

A constructor without argument stands for the field of the same name, and `TagsAt(index)` or
`TagsAtExn(index)` for an item of `Tags`.
