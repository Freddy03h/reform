module Lenses = %lenses(
  type state = {
    iban: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let empty = {iban: ""}

let parse = rules(_ => [On(Iban, Rule.nonEmpty)])
