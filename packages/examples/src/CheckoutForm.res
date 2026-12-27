// The form of an order. It holds two addresses.

module Lenses = %lenses(
  type state = {
    shipping: AddressForm.state,
    // None: same as the shipping address
    billing: option<AddressForm.state>,
  }
)

include Lenses
include ReForm.Make(Lenses)

// The rules of an address are a rule like any other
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
