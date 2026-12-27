---
title: Showing errors
description: "When an error appears, and when it goes away."
---

ReForm knows every error of the current values at any time. What changes is which ones are
**visible**: nobody wants to read "Required" on a form they just opened.

| Moment | Visible errors |
| --- | --- |
| The form opens | none |
| The user submits | all of them |
| A visible error is fixed | it goes away on the same keystroke |
| `validate()` on a field | the one of this field |

## Choosing the moment

By default, errors wait for the first submit. To show the error of a field as soon as it changes:

```rescript nocheck
Form.useForm(~initialState, ~parse, ~onSubmit, ~validationStrategy=OnChange)
```

To wait until the user leaves the field, call `validate` in your input:

```rescript nocheck
<input value onChange onBlur={_ => validate()} />
```

[Sign up](../use-cases/sign-up.mdx) does this, and skips fields that are still empty.

## Checking some fields

`form.validateFields([Field(Name), Field(Email)])` shows the errors of these fields and returns
`true` when there is none. `form.validateExcept([Field(Notes)])` does the same for all the others.
This is what [a form in steps](../use-cases/wizard.mdx) needs.

`Field(…)` wraps each name because an array only holds values of one type, and the fields of a string and of
a number do not have the same one.

## Listing them

`ReForm.useErrors()` returns the visible errors of the whole form, in the order of your rules, with
the name of each field. Give this name to the `id` of your inputs, and
[an error summary or focusing the first error](../use-cases/accessible.mdx) takes a few lines.

## An error on the whole form

Some errors belong to no field, such as two dates in the wrong order. Add a rule after yours:

```rescript nocheck
let parse =
  rules(_ => [On(Start, date), On(End, date)])->Rule.andThen(
    Rule.ensure(({start, end}) => start <= end, "The end comes before the start"),
  )
```

It has no field to be shown on, so it goes to the [status](./sending.md#status) as
`SubmitFailed(Some(message))` when the user submits. `form.errors` and `ReForm.useErrors()` do not list
it: show it next to the submit button, from `ReForm.useStatus()`.
