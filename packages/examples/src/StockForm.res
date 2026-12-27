// The form of the table

module Lenses = %lenses(
  type state = {
    rows: array<StockRowForm.state>,
  }
)

include Lenses
include ReForm.Make(Lenses)

let parse = rules(_ => [On(Rows, Rule.array(StockRowForm.parse))])

module Rows = {
  let make = nestedArrayField(Rows, StockRowForm.nested)
}
