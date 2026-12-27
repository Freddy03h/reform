module Question = {
  module Lenses = %lenses(type state = {title: string, choices: array<string>})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {title: "", choices: ["", ""]}
  let twoChoices = Rule.ensure(choices => choices->Array.length >= 2, "At least two choices")
  let parse = rules(_ => [
    On(Title, Rule.nonEmpty),
    On(Choices, twoChoices->Rule.andThen(Rule.array(Rule.nonEmpty))),
  ])

  module Fields = {
    @react.component
    let make = () => {
      let form = useFormExn()
      <>
        <Field field=Title render={Ui.text(~label="Question")} />
        {useItemKeys(Choices)
        ->Array.mapWithIndex((key, index) =>
          <div className="row" key>
            <Field
              field={ChoicesAtExn(index)}
              render={Ui.text(~label=`Choice ${(index + 1)->Int.toString}`)}
            />
            <Ui.Button label="Remove" onClick={() => form.arrayRemoveByIndex(Choices, index)}>
              {"×"->React.string}
            </Ui.Button>
          </div>
        )
        ->React.array}
        <Field
          field=Choices
          render={({error}) =>
            error->Option.mapOr(React.null, error =>
              <p className="field-error" role="alert"> {error->React.string} </p>
            )}
        />
        <Ui.Button onClick={() => form.arrayPush(Choices, "")}>
          {"Add a choice"->React.string}
        </Ui.Button>
      </>
    }
  }
}

module Form = {
  module Lenses = %lenses(type state = {questions: array<Question.state>})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Questions, Rule.array(Question.parse))])

  module NestedQuestions = {
    let make = nestedArrayField(Questions, Question.nested)
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={questions: [Question.empty]},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async survey => {
      await Server.save(survey)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.NestedQuestions>
        {(~index) =>
          <fieldset>
            <legend> {`Question ${(index + 1)->Int.toString}`->React.string} </legend>
            <Question.Fields />
            <Ui.Button onClick={() => form.arrayRemoveByIndex(Questions, index)}>
              {"Remove this question"->React.string}
            </Ui.Button>
          </fieldset>}
      </Form.NestedQuestions>
      <Ui.Button onClick={() => form.arrayPush(Questions, Question.empty)}>
        {"Add a question"->React.string}
      </Ui.Button>
      <Ui.Submit label="Publish" />
    </form>
  </Form.Provider>
}
