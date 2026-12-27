// The form of an address. It knows nothing about the forms that use it.

module Lenses = %lenses(
  type state = {
    street: string,
    city: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let empty = {street: "", city: ""}

let parse = rules(_ => [On(Street, Rule.nonEmpty), On(City, Rule.nonEmpty)])
