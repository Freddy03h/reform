---
title: Migrating
description: "From @rescriptbr/reform 12 to @freddy03h/reform 13."
---

This version keeps the idea of ReForm, a type-safe field for each value, and changes what surrounds
it. Expect to touch every form, with the compiler pointing at each place.

| `@rescriptbr/reform` 12 | `@freddy03h/reform` 13 |
| --- | --- |
| `@rescriptbr/reschema`, `Validation.schema([…])` | `rules(_ => […])`, or `parser` to convert |
| `email(Email)`, `nonEmpty(Name)` | `On(Email, Rule.email)`, `On(Name, Rule.nonEmpty)` |
| `string(~min, …)`, `regExp(~matches, …)`, `true_`, `custom`… | `On(Name, Rule.ensure(predicate, "…"))` |
| `~error="…"`, `~i18n` | `rule->Rule.withError("…")` |
| `use(~schema, …)` | `use(~parse, …)` |
| errors on change by default | on submit by default, see [Showing errors](./errors.md) |
| `onSubmit` calls `raiseSubmitFailed`, returns `None` | `onSubmit` returns a promise of a `result` |
| `form.values`, `form.formState`, `form.isSubmitting` | `useWatch`, `useStatus` |
| `form.setFieldValue`, `form.setValues` | `form.handleChange`, `form.resetForm(~values)` |
| `form.handleChangeWithCallback(field, fn)` | `form.handleChange(field, fn(form.getValues().field))` |
| `form.getNestedFieldError(field, index)` | [a nested form](./nested.md), or `ItemsAtExn(index)` |
| `Field` with `renderOnMissingContext` | `Field`, which says when the `Provider` is missing |
| `useFormContext()`, `useField()` return an `option` | `useFormExn()`, `useField()` return the value |

The two changes that need some thought:

- **Submitting.** The form used to be told what happened. Now it waits for the promise: return
  `Ok()` or an error, and remove the calls that changed the state of the form.
- **Reading values.** The component that calls `use` no longer renders at every keystroke. Move what
  displays a value into a component of its own. See [Reading values](./rendering.md).
