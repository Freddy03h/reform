// The form of a survey. It holds an array of questions.

module Lenses = %lenses(
  type state = {
    questions: array<QuestionForm.state>,
  }
)

include Lenses
include ReForm.Make(Lenses)

let parse = rules(_ => [On(Questions, Rule.array(QuestionForm.parse))])

// The component that opens each question

module Questions = {
  let make = nestedArrayField(Questions, QuestionForm.nested)
}
