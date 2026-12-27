---
title: Schema libraries
description: "Use Zod, Valibot or Sury instead of the rules, or with them."
---

ReForm does not need a schema library: [`rules` and `parser`](./rules.md) are enough. But your
application may have schemas already, to check what its server sends for example. A form can use them.

[Zod](https://zod.dev), [Valibot](https://valibot.dev), [Sury](https://github.com/DZakh/sury) and many
others follow the same standard, [Standard Schema](https://standardschema.dev).
`ReForm.StandardSchema.rule` turns any of their schemas into a rule. ReForm depends on none of them:
install the one you like.

## With Sury

Sury has ReScript types, and version 11 needs ReScript 12. One line tells the compiler that they follow the
standard. Write it once, next to your other bindings:

```rescript title="Schema.res"
external standard: S.t<'output> => ReForm.StandardSchema.t<'input, 'output> = "%identity"
```

A schema can then check the whole form, and convert it:

```rescript
type product = {name: string, price: float}

module Product = {
  module Lenses = %lenses(type state = {name: string, price: string})
  include Lenses
  include ReForm.Make(Lenses)

  let schema = S.schema((s): product => {
    name: s.matches(S.string->S.minLength(1, ~message="Required")),
    // What was typed, then what it becomes
    price: s.matches(
      S.string->S.to(S.float->S.meta({errorMessage: {catchAll: "Must be a number"}})),
    ),
  })

  let parse: Rule.t<state, product> = ReForm.StandardSchema.rule(schema->Schema.standard)
}
```

`onSubmit` receives the `product`. Write the type of `parse`, as above: Sury only knows what a schema
gives, not what it takes.

[Use a schema](../use-cases/booking.mdx) is a complete form.

## With Zod or Valibot

A schema written in JavaScript or TypeScript is an
[`external`](https://rescript-lang.org/docs/manual/external/). You tell its types, and the compiler trusts
you:

```rescript
@module("./schemas") external schema: ReForm.StandardSchema.t<Product.state, product> = "product"

let parse = ReForm.StandardSchema.rule(schema)
```

## One field only

It is a rule like any other, so it fits in `rules`, in `check` and in `Rule.andThen`:

```rescript
module SignUp = {
  module Lenses = %lenses(type state = {website: string, password: string, confirmation: string})
  include Lenses
  include ReForm.Make(Lenses)

  let website = S.string->S.pattern(/^https:/, ~message="Starts with https:")

  let parse = rules(({password}) => [
    On(Website, ReForm.StandardSchema.rule(website->Schema.standard)),
    On(Confirmation, Rule.ensure(value => value == password, "The passwords differ")),
  ])
}
```

This is often the best of both: the schema for what is hard to check, and the compiler for the names of
the fields.

## What changes with a schema

- **Names are not checked by the compiler.** ReForm finds the field of an error from its key: `price` is
  `Price`. This works in nested forms, arrays and variants. When a key has another name, because of
  `@as` for example, the error has no field to appear on and only `form.errors` has it. Give a schema to
  this field alone, as above.
- **A comparison between two fields waits.** In these libraries, a check on the whole object only runs
  once each field is valid. A rule answers at once.
- **It must answer at once.** A schema that returns a promise is refused, since
  [a rule runs while rendering](./rules.md#a-rule-only-computes). Ask a server with
  [an effect](../use-cases/username.mdx).
- **Look at the messages.** The default ones are made for developers, such as `Expected number, received
  "abc"`.
- **Sury writes code while running**, with `new Function`. It fails on a page whose Content Security
  Policy forbids it, where Valibot works.
