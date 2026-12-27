---
title: Splitting a form into files
description: "What goes where, once a form has several levels or is used in several places."
---

A small form fits in one file, with a `module Form` followed by its component. The examples of this
site do so. When a form is nested in another one, or used by several pages, give it a file. A file is
[a module](../reading-the-examples.md#modules), so the content of `module Form = { … }` moves there as it is.

| File | Holds | Knows about |
| --- | --- | --- |
| `AddressForm.res` | the values of an address, and its rules | nothing else |
| `AddressFields.res` | the inputs of an address | `AddressForm` |
| `CheckoutForm.res` | the values of an order, its rules, and how to open its addresses | `AddressForm` |
| `Checkout.res` | the page: creates the form, renders it, sends it | all of them |

Files whose name ends in `Form` describe data: no component to read there, and no HTML. The other ones
are React components.

## The inner form

```rescript title="AddressForm.res"
module Lenses = %lenses(
  type state = {
    street: string,
    city: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let empty = {street: "", city: ""}

let parse = rules(_ => [
  On(Street, Rule.nonEmpty),
  On(City, Rule.nonEmpty),
])
```

`empty` and `parse` live with the type they depend on. Add a field to the address: everything to
complete is in this file, and in the one that renders it.

## Its inputs

```rescript title="AddressFields.res"
@react.component
let make = () => <>
  <AddressForm.Field
    field=Street
    render={({value, handleChange}) =>
      <input value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />}
  />
  <AddressForm.Field
    field=City
    render={({value, handleChange}) =>
      <input value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />}
  />
</>
```

They read the closest `AddressForm` above them, so they need no prop. They work in an order, and as
well in a page where the address is the whole form, created with
`AddressForm.useForm`.

## The outer form

```rescript title="CheckoutForm.res"
module Lenses = %lenses(
  type state = {
    shipping: AddressForm.state,
    billing: option<AddressForm.state>,
  }
)

include Lenses
include ReForm.Make(Lenses)

let parse = rules(_ => [
  On(Shipping, AddressForm.parse),
  On(Billing, Rule.optional(AddressForm.parse)),
])

// The components that open each address

module Shipping = {
  let make = nestedField(Shipping, AddressForm.nested)
}

module Billing = {
  let make = nestedOptionField(Billing, AddressForm.nested)
}
```

These two components are here because they belong to the shape of the form, not to a page. Being at the
top level of a file, they are also created only once.

## The page

```rescript title="Checkout.res"
@react.component
let make = () => {
  let form = CheckoutForm.useForm(
    ~initialState={shipping: AddressForm.empty, billing: None},
    ~parse=CheckoutForm.parse,
    ~onSubmit=CheckoutForm.promise(async order => {
      await Api.save(order)
      Ok()
    }),
  )

  <CheckoutForm.Provider value=form>
    <form onSubmit=form.onSubmit>
      <CheckoutForm.Shipping>
        <AddressFields />
      </CheckoutForm.Shipping>

      <button type_="submit"> {"Order"->React.string} </button>
    </form>
  </CheckoutForm.Provider>
}
```

`onSubmit` stays in the page: the same form can create an order here, and change one elsewhere.

## Complete examples

[Two addresses](../use-cases/checkout.mdx) is this form with all its inputs.
[Survey](../use-cases/survey.mdx) has one more level, [Invoice](../use-cases/invoice.mdx) converts the
values of each line, and [Choose a payment method](../use-cases/payment.mdx) opens the cases of a
variant.
