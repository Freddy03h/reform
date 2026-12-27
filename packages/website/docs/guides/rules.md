---
title: Rules and conversions
description: "Check the input, and turn it into what your server expects."
---

A rule is a function. It receives a value and returns either the value to use, in `Ok`, or errors, in
`Error`:

```rescript
let positive: ReForm.Rule.t<float, float> = price =>
  price > 0. ? Ok(price) : ReForm.Rule.error("Must be more than 0")
```

`Rule.t<float, float>` is the type of a rule that takes a `float` and gives a `float`. The dot in `0.` makes
it a `float`: ReScript does not mix them with whole numbers.

`Rule.ensure` writes the same thing shorter:

```rescript
let positive = ReForm.Rule.ensure(price => price > 0., "Must be more than 0")
```

## A rule only computes

ReForm calls `parse` **while rendering**: when the form opens, at every change and at every submit.
In development, `StrictMode` calls it twice. So a rule, like a component, only computes its result:

- **No request, no `setState`, no write anywhere.** To ask a server, use
  [an effect and `addErrors`](../use-cases/username.mdx), or answer from
  [`onSubmit`](./sending.md).
- **No exception.** It would go through the component, as any error thrown while rendering, and take
  the page down unless an error boundary catches it. When you call a function that may throw, turn the
  exception into an error:

```rescript
let json = ReForm.Rule.ensure(text =>
  switch JSON.parseOrThrow(text) {
  | _ => true
  | exception _ => false
  }
, "Not valid JSON")
```

- **Nothing slow**, since it runs at every keystroke.

## Sending what was typed: `rules`

When the values are sent as they are, list the rules. The function receives all the values, so a
rule can depend on another field.

```rescript
module Password = {
  module Lenses = %lenses(type state = {password: string, confirmation: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(({password}) => [
    On(Password, Rule.nonEmpty),
    On(Confirmation, Rule.ensure(value => value == password, "The passwords differ")),
  ])
}
```

Errors always follow the values: when `password` changes, the error of `confirmation` is computed
again. Nothing to declare for that.

## Sending something else: `parser`

An input holds a string, but your server wants a number. `parser` gives you `check`, which returns
the converted value of a field in `Some`, or `None` after noting its error.

```rescript
type product = {name: string, price: float, stock: option<int>}

module Product = {
  module Lenses = %lenses(type state = {name: string, price: string, stock: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = parser((_, {check}) => {
    let name = check(Name, Rule.nonEmpty)
    let price = check(Price, Rule.float->Rule.andThen(positive))
    let stock = check(Stock, Rule.blank(Rule.int))

    switch (name, price, stock) {
    | (Some(name), Some(price), Some(stock)) => Some({name, price, stock}: product)
    | _ => None
    }
  })
}
```

`onSubmit` then receives a `product`. The compiler refuses to send a price that was never checked:
there is no `Float.fromString(…)->Option.getOrThrow` left to write.

The `switch` reads: when the three values are there, build the product, otherwise nothing.
`Some({…}: product)` names the type, since `state` has fields with the same names.

Check every field before the `switch`, as above, so that the user sees every error at once.

## Converting one field among many

`parser` also gives `rules`, for the fields that are sent as they were typed. A form of ten fields
with a single number has a single field to convert:

```rescript
module Book = {
  module Lenses = %lenses(type state = {title: string, author: string, price: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = parser((values, {check, rules}) => {
    // Sent as they were typed
    rules([On(Title, Rule.nonEmpty), On(Author, Rule.nonEmpty)])

    // Converted
    check(Price, Rule.float)->Option.map(price => (values, price))
  })
}
```

`onSubmit` receives the values with the price, and never runs while one of the `rules` refuses: what
you return only counts when there is no error. See [Convert one field](../use-cases/book.mdx).

## Rules that come with ReForm

| Rule | Accepts | Gives |
| --- | --- | --- |
| `nonEmpty` | a string that is not `""` | the string |
| `email` | `ada@example.com` | the string |
| `float` | `" 12.5 "`, but not `"12.5kg"` | a `float` |
| `int` | `"12"`, but not `"1.5"` | an `int` |
| `required` | `Some(value)` | `value` |
| `ensure(predicate, message)` | what the predicate accepts | the same value |

And to combine them:

| Function | Use |
| --- | --- |
| `rule->andThen(next)` | `next` receives what `rule` gives |
| `rule->withError("…")` | replaces the message |
| `blank(rule)` | a blank string is `None`, otherwise `rule` applies |
| `optional(rule)` | `None` is fine, otherwise `rule` applies |
| `array(rule)` | applies `rule` to every item |

`withError` replaces every message of the rule before it. After `andThen`, that means both messages, so
put it right after the rule it is about:

```rescript
let password =
  ReForm.Rule.nonEmpty
  ->ReForm.Rule.withError("Choose a password")
  ->ReForm.Rule.andThen(
    ReForm.Rule.ensure(value => value->String.length >= 8, "At least 8 characters"),
  )
```

There is no rule for lengths, dates or phone numbers: `ensure` with your own message is one line.
A schema of Zod, Valibot or Sury can be a rule too: see [Schema libraries](./schemas.md).

## The rules of your application

ReForm only brings the rules that most forms need, with messages in English. When several forms share
a check or a wording, write your own once, in a file of your application:

```rescript title="Rules.res"
open ReForm.Rule

let required = nonEmpty->withError("Champ obligatoire")

let minLength = length =>
  ensure(
    value => value->String.length >= length,
    `Au moins ${length->Int.toString} caractères`,
  )
```

A form uses them like any other rule:

```rescript nocheck
On(Password, Rules.required->Rule.andThen(Rules.minLength(8)))
```

## Translated messages

When the language can change while the application runs, build the rules inside a function that receives your translations, and call it
where you call `useForm`:

```rescript
module Login = {
  module Lenses = %lenses(type state = {email: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = (~required) => rules(_ => [On(Email, Rule.nonEmpty->Rule.withError(required))])
}
```

```rescript nocheck
Login.useForm(~parse=Login.parse(~required=t("required")), …)
```
