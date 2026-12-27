// The form of an invoice line

// What the server expects
type line = {label: string, quantity: int, price: float}

// What the user types
module Lenses = %lenses(
  type state = {
    label: string,
    quantity: string,
    price: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let empty = {label: "", quantity: "1", price: ""}

let parse = parser((_, {check}) => {
  let label = check(Label, Rule.nonEmpty)
  let quantity = check(Quantity, Rule.int)
  let price = check(Price, Rule.float)

  switch (label, quantity, price) {
  | (Some(label), Some(quantity), Some(price)) => Some(({label, quantity, price}: line))
  | _ => None
  }
})

// An unfinished line counts for nothing
let amount = line =>
  switch parse(line) {
  | Ok({quantity, price}) => quantity->Int.toFloat *. price
  | Error(_) => 0.
  }
