---
title: Migrating
description: "From @rescriptbr/reform 12 to @freddy03h/reform 13."
---

This version keeps the idea of ReForm, a type-safe field for each value, and changes what surrounds
it. Expect to touch every form, with the compiler pointing at each place.

| `@rescriptbr/reform` 12 | `@freddy03h/reform` 13 |
| --- | --- |
| `@rescriptbr/reschema`, `Validation.schema([…])` | `rules(_ => […])`, or `parser` to convert |
| schemas shared with the rest of the application | [`ReForm.StandardSchema`](./schemas.md), with the library you like |
| `email(Email)`, `nonEmpty(Name)` | `On(Email, Rule.email)`, `On(Name, Rule.nonEmpty)` |
| `string(~min, …)`, `regExp(~matches, …)`, `true_`, `custom`… | `On(Name, Rule.ensure(predicate, "…"))` |
| `~error="…"`, `~i18n` | `rule->Rule.withError("…")` |
| `use(~schema, …)` | `useForm(~parse, …)`, a name that React Compiler and linters know as a hook |
| errors on change by default | on submit by default, see [Showing errors](./errors.md) |
| `onSubmit=({state, send, raiseSubmitFailed}) => …` | `onSubmit=({output, form, send}) => …`, still a side effect |
| `raiseSubmitFailed(Some("…"))` | `send(Failed("…"))` |
| `onSubmitFail=({state}) => state.fieldsState…` | `onSubmitFail=({errors, formState}) => …`, see [When a rule refuses](./sending.md#when-a-rule-refuses) |
| `use(…, ())` | `useForm(…)`, without the final `()` |
| `<Provider value={Some(form)}>` | `<Provider value=form>` |
| `form.values`, `form.formState` | the same |
| `form.isSubmitting` | `form.formState == Submitting` |
| `form.setFieldValue`, `form.setValues` | `form.handleChange`, `form.resetForm(~values)` |
| `form.handleChangeWithCallback(field, fn)` | `form.handleChange(field, fn(form.values.field))` |
| `form.getNestedFieldError(field, index)` | [a nested form](./nested.md), or `ItemsAtExn(index)` |
| `Field` with `renderOnMissingContext` | `Field`, which says when the `Provider` is missing |
| `useFormContext()`, `useField()` return an `option` | `useFormExn()`, `useField()` return the value |

The change that needs some thought is submitting. `onSubmit` is still a side effect of
[ReScript React Update](https://github.com/bloodyowl/rescript-react-update) that may return a cancel
function. It is now called when the form is reset as well, and no longer once the answer came. The
side effect must end with `send(Saved)`, `send(Refused(…))` or `send(Failed(…))`: the form stays
`Submitting` until then. See [Sending the form](./sending.md).
