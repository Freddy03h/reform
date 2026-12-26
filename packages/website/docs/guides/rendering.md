---
title: Reading values
description: "Only the components that read a value render again when it changes."
---

`Form.use` never renders your component again. A keystroke renders the input that received it, and
the components that read its value. This holds for a form of three fields as for
[a table of 400 inputs](../use-cases/stock.mdx), without anything to memoize.

It has one consequence: **the component that calls `Form.use` does not see the values change.** Read
them where you need them.

```rescript
module Form = {
  module Lenses = %lenses(type state = {price: string, quantity: string})
  include Lenses
  include ReForm.Make(Lenses)
}

module Total = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let total = form->Form.useWatch(({price, quantity}) =>
      switch (Form.Rule.float(price), Form.Rule.int(quantity)) {
      | (Ok(price), Ok(quantity)) => price *. quantity->Int.toFloat
      | _ => 0.
      }
    )
    <output> {total->Float.toString->React.string} </output>
  }
}
```

`Total` renders when the total changes, not when a value it was computed from does.

| To read | Use |
| --- | --- |
| a value, while rendering | `Form.useWatch(form, values => …)` |
| a field with its error | `Form.useField(Price)` or `<Form.Field>` |
| the status | `ReForm.useStatus()` |
| the visible errors | `ReForm.useErrors()` |
| anything, in an event handler | `form.getValues()`, `form.getStatus()`, `form.getErrors()` |

`form.getValues()` is always up to date, even right after `form.handleChange`. Called while
rendering, it would not make the component follow the value.

## Reacting to a change

`useWatch` with an effect is all you need to [keep a draft](../use-cases/draft.mdx) or to
[update the address of the page](../use-cases/filters.mdx).

When one field must change with another, do it in the same event instead of an effect:

```rescript nocheck
handleChange: country => {
  field.handleChange(country)
  form.handleChange(City, "")
}
```
