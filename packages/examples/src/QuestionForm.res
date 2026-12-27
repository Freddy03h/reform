// The form of a question. It holds an array of choices.

module Lenses = %lenses(
  type state = {
    title: string,
    choices: array<string>,
  }
)

include Lenses
include ReForm.Make(Lenses)

let empty = {title: "", choices: ["", ""]}

let twoChoices = Rule.ensure(choices => choices->Array.length >= 2, "At least two choices")

let parse = rules(_ => [
  On(Title, Rule.nonEmpty),
  On(Choices, twoChoices->Rule.andThen(Rule.array(Rule.nonEmpty))),
])
