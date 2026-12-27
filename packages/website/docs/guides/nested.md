---
title: Nested forms and arrays
description: "Write the form of an address once, and use it wherever there is an address."
---

A form can contain other forms. The inner one is a normal form, and knows nothing about where it is
used.

```rescript
module Address = {
  module Lenses = %lenses(type state = {street: string, city: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Street, Rule.nonEmpty), On(City, Rule.nonEmpty)])
}
```

The outer one uses `Address.parse` as a rule, since it is one, and creates the component that opens
the inner form:

```rescript
module Order = {
  module Lenses = %lenses(
    type state = {
      shipping: Address.state,
      billing: option<Address.state>,
      others: array<Address.state>,
    }
  )
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [
    On(Shipping, Address.parse),
    On(Billing, Rule.optional(Address.parse)),
    On(Others, Rule.array(Address.parse)),
  ])

  module Shipping = {
    let make = nestedField(Shipping, Address.nested)
  }
  module Billing = {
    let make = nestedOptionField(Billing, Address.nested)
  }
  module Others = {
    let make = nestedArrayField(Others, Address.nested)
  }
}
```

Inside `<Order.Shipping>`, `Address.Field` reads and writes the shipping address:

```rescript
module AddressFields = {
  @react.component
  let make = () => <>
    <Address.Field
      field=Street
      render={({value, handleChange}) =>
        <input value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />}
    />
    <Address.Field
      field=City
      render={({value, handleChange}) =>
        <input value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />}
    />
  </>
}

module OrderFields = {
  @react.component
  let make = () => <>
    <Order.Shipping>
      <AddressFields />
    </Order.Shipping>

    <Order.Billing>
      <AddressFields />
    </Order.Billing>

    <Order.Others> {(~index as _) => <AddressFields />} </Order.Others>
  </>
}
```

There is one form, one status and one submit, held by the root. `nestedOptionField` renders nothing
when the value is `None`.

Create these components once, at the top level of a module. Created while rendering, they would be
new components every time, and their inputs would lose the focus.

With several levels, give each form its own file: see
[Splitting a form into files](./splitting.md).

## Arrays

Inside the array, any component can change it:

```rescript nocheck
let order = Order.useFormExn()

order.arrayPush(Others, {street: "", city: ""})
order.arrayRemoveByIndex(Others, index)
```

Errors, focus and local state follow each item when others are added, moved or removed. ReForm keeps
the React keys for you.

For an array of plain values there is no inner form. Use `ItemsAtExn(index)` as a field, with keys from
`useItemKeys`: see [Invite a team](../use-cases/team.mdx).

## Variants

`nestedCaseField` opens the form held by one constructor of a variant. Tell it how to read the value
and how to put it back: see [Choose a payment method](../use-cases/payment.mdx).
