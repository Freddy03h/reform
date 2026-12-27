// The form of an invoice. It holds an array of lines.

// What the server expects
type invoice = {customer: string, lines: array<LineForm.line>}

// What the user types
module Lenses = %lenses(
  type state = {
    customer: string,
    lines: array<LineForm.state>,
  }
)

include Lenses
include ReForm.Make(Lenses)

let someLines = Rule.ensure(lines => lines->Array.length > 0, "Add at least one line")

let parse = parser((_, {check}) => {
  let customer = check(Customer, Rule.nonEmpty)
  let lines = check(Lines, someLines->Rule.andThen(Rule.array(LineForm.parse)))

  switch (customer, lines) {
  | (Some(customer), Some(lines)) => Some(({customer, lines}: invoice))
  | _ => None
  }
})

// The component that opens each line

module Lines = {
  let make = nestedArrayField(Lines, LineForm.nested)
}
