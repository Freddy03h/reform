---
title: Reading values
description: "`form.values` holds the values. What renders again when they change, and how to render less."
---

`form.values` holds the values, in the component that calls `Form.useForm` as in the ones inside the
`Provider`. The latter get the form with `Form.useFormExn()`:

```rescript
module Form = {
  module Lenses = %lenses(type state = {price: string, quantity: string})
  include Lenses
  include ReForm.Make(Lenses)
}

module Total = {
  @react.component
  let make = () => {
    let {price, quantity} = Form.useFormExn().values

    let total = switch (Form.Rule.float(price), Form.Rule.int(quantity)) {
    | (Ok(price), Ok(quantity)) => price * quantity->Int.toFloat
    | _ => 0.
    }

    <output> {total->Float.toString->React.string} </output>
  }
}
```

A rule is a function, so `Form.Rule.float` can be called to read a number.

| To read | Use |
| --- | --- |
| the values | `form.values` |
| a field with its error | `<Form.Field>` or `Form.useField(Price)` |
| the status | `form.formState` and `form.isDirty`, or `ReForm.useStatus()` in any form |
| the visible errors | `form.errors`, or `ReForm.useErrors()` in any form |

## Reacting to a change

An effect is all you need to [keep a draft](../use-cases/draft.mdx) or to
[update the address of the page](../use-cases/filters.mdx). Depend on `form.values`, or on one of its
fields: they stay the same objects until they change.

When one field must change with another, do it in the same event instead of an effect:

```rescript nocheck
handleChange: country => {
  field.handleChange(country)
  form.handleChange(City, "")
}
```

As with any React state, `form.values` still holds the previous values until the next render. Changes
made in the same event add up all the same.

## Rendering less

The state lives in the component that calls `useForm`, with
[ReScript React Update](https://github.com/bloodyowl/rescript-react-update). It renders at every
keystroke, and React renders what it contains. This is fast enough for most forms, and you can stop
reading here.

Everything ReForm gives to a field keeps its identity until this field changes. So
[memoization](https://react.dev/reference/react/memo) works, whether you or a compiler write it.

### With React Compiler

[React Compiler](https://react.dev/learn/react-compiler) memoizes your components for you. Then a
keystroke renders the field that received it, and what reads the values.

It works on the JavaScript that ReScript writes. Ask ReScript to keep the JSX, which helps the compiler
to recognize components, in `rescript.json`:

```json
{
  "jsx": { "version": 4, "preserve": true }
}
```

Your bundler then has to accept JSX in the compiled files.

### By hand

Wrap your input in `React.memo`, and give it the `field` as it is:

```rescript
module Input = {
  @react.component
  let make = (~field: ReForm.fieldInterface<string>, ~label) =>
    <label>
      {label->React.string}
      <input
        value={field.value}
        onChange={event => ReForm.Helpers.handleChange(field.handleChange, event)}
      />
    </label>

  let make = React.memo(make)
}
```

```rescript nocheck
<Form.Field field=Email render={field => <Input field label="Email" />} />
```

This `render` is a new function at each render, so it runs again. It costs little: `Input` has
received the same `field`, and React stops there.

For a large form, stop earlier: move the fields into a component without props, wrapped in
`React.memo`. Only the field that changed renders. [A large table](../use-cases/stock.mdx) does it with
400 inputs.
