---
title: Reading the examples
description: "The ReScript you meet in this documentation, for React developers."
---

You know React, on the web or with React Native, and have read little ReScript. This page explains the
few things that the examples use all the time, next to the JavaScript you would write. Skip it if you
already write ReScript.

It is not a course. Each part links to the official documentation, which starts with
[ReScript for JavaScript developers](https://rescript-lang.org/docs/manual/rescript-for-javascript-developers) and
[ReScript React](https://rescript-lang.org/docs/react/introduction/).

## A field, twice

This is a field of a form, as you will see it everywhere:

```rescript nocheck
<Form.Field
  field=Email
  render={({value, error, handleChange}) => <>
    <label>
      {"Email"->React.string}
      <input
        type_="email"
        value
        onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
      />
    </label>
    <p role="alert"> {error->Option.getOr("")->React.string} </p>
  </>}
/>
```

And this is what it would be in JavaScript:

```jsx
<Form.Field
  field="Email"
  render={({ value, error, handleChange }) => (
    <>
      <label>
        Email
        <input
          type="email"
          value={value}
          onChange={(event) => handleChange(event.target.value)}
        />
      </label>
      <p role="alert">{error ?? ""}</p>
    </>
  )}
/>
```

It is the same React, with a few differences in the writing:

- `{"Email"->React.string}` is the text `Email`: a text has to be
  [turned into an element](https://rescript-lang.org/docs/react/rendering-elements/).
- `value` is `value={value}`: a prop alone takes the variable of the same name,
  [not `true`](https://rescript-lang.org/docs/manual/jsx/).
- `type_` is `type`, which is a keyword of the language.
- `a->f(b)` is `f(a, b)`: with the [pipe](https://rescript-lang.org/docs/manual/pipe/), what is on the left
  becomes the first argument.
- `error->Option.getOr("")` is `error ?? ""`: see
  [a value that may be missing](#a-value-that-may-be-missing).
- There is no `return`: a function
  [returns its last expression](https://rescript-lang.org/docs/manual/function/).

`ReForm.Helpers.handleChange` reads `event.target.value` and gives it to `handleChange`. React Native does
not need it, since `onChangeText` already gives the text.

## Names before arguments

```rescript nocheck
Form.useForm(~initialState={email: ""}, ~parse=Form.parse, ~onSubmit)
```

An argument with a `~` is [given by its name](https://rescript-lang.org/docs/manual/function/), as the
properties of an object would be in JavaScript: `useForm({ initialState, parse, onSubmit })`. `~onSubmit`
alone takes the variable of the same name.

## A value that may be missing

There is no `null` and no `undefined`. A value that may be missing is an
[`option`](https://rescript-lang.org/docs/manual/null-undefined-option/): either `Some(value)`, or `None`.
The error of a field is one, since most of the time there is none.

A function that can fail returns a [`result`](https://rescript-lang.org/docs/manual/api/stdlib/result/):
either `Ok(value)`, or `Error(reason)`. This is how a rule accepts or refuses what was typed.

The compiler makes you look at both cases before you use the value, usually with a `switch`:

```rescript
let message = price =>
  switch ReForm.Rule.float(price) {
  | Ok(price) => `You pay ${price->Float.toString}`
  | Error(_) => "This is not a price"
  }
```

A `switch` [gives a value](https://rescript-lang.org/docs/manual/pattern-matching-destructuring/), and
`_` stands for something that you do not use.

## One of several cases

A [variant](https://rescript-lang.org/docs/manual/variant/) lists what a value can be. TypeScript has unions
for this:

```rescript
type payment = Card(string) | Transfer({iban: string}) | OnDelivery
```

```ts
type Payment =
  | { kind: "Card"; number: string }
  | { kind: "Transfer"; iban: string }
  | { kind: "OnDelivery" };
```

`Card`, `Transfer` and `OnDelivery` are the **constructors** of the variant. They always start with a
capital letter, and some of them carry a value. `Some`, `None`, `Ok` and `Error` are constructors too.

ReForm uses them for the status of a form, such as `Submitting` or `SubmitFailed(message)`, and for the
names of the fields: `Email` is a constructor, not a component nor a string. This is how the compiler
refuses a field that does not exist.

## Modules

A [module](https://rescript-lang.org/docs/manual/module/) groups types, values and components. Each file is
one, `Login.res` is the module `Login`, and there is nothing to import. A module can also be written inside
a file, with `module Form = { … }`.

A React component is a module with a function called `make`. `<Fields.Submit />` renders
`Fields.Submit.make`.

Every form of this site starts with the same lines:

```rescript
module Form = {
  // 1. The type of what the user types, and the names of its fields
  module Lenses = %lenses(type state = {email: string, tags: array<string>})

  // 2. Everything that `Lenses` has is now in `Form` as well
  include Lenses

  // 3. And everything that ReForm makes for these fields
  include ReForm.Make(Lenses)
}
```

`ReForm.Make` is a [function from a module to a module](https://rescript-lang.org/docs/manual/module-functions/).
Think of `createForm(lenses)` in JavaScript: it returns `useForm`, `Provider`, `Field`, `rules` and
[the rest](./api.md), made for this form. `include` copies them, so that you write `Form.useForm`, and just
`rules` inside `Form`.

You can copy these lines and only change the fields.

## What `%lenses` writes

`%lenses` runs when your code is compiled, as a Babel plugin would. In ReScript this is called a **ppx**. From the type
of the values, it writes the names of the fields, with a function to read each one (getter) and another to
replace it (setter).

| You write | You can use |
| --- | --- |
| `email: string` | `Email` |
| `firstName: string` | `FirstName` |
| `tags: array<string>` | `Tags`, and `TagsAtExn(index)` for one of them |

This code [can be written by hand](./api.md#without-the-ppx) too.

## Reading a type

| Type | In TypeScript |
| --- | --- |
| `array<string>` | `Array<string>` |
| `option<string>` | `string \| undefined` |
| `string => unit` | `(value: string) => void` |
| `promise<int>` | `Promise<number>` |
| `'value` | a generic, such as `Value` |
| `int` and `float` | `number` |

You seldom write types: the compiler finds them. You only name the one of an argument when it cannot, as in
`({email}: Form.state) => …`.

Two more habits:

- A name that ends in `Exn` belongs to a function that throws when there is nothing to give. `useFormExn` throws outside
  of a `Provider`.
- [`external`](https://rescript-lang.org/docs/manual/external/) gives a type to something written in JavaScript.

For a sign that is not here, look it up in the
[syntax lookup](https://rescript-lang.org/syntax-lookup/).
