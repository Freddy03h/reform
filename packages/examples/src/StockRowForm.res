// The form of a row

module Lenses = %lenses(
  type state = {
    name: string,
    quantity: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let parse = rules(_ => [On(Name, Rule.nonEmpty), On(Quantity, Rule.int)])
