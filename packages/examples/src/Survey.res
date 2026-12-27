@react.component
let make = () => {
  let form = SurveyForm.useForm(
    ~initialState={questions: [QuestionForm.empty]},
    ~parse=SurveyForm.parse,
    ~onSubmit=SurveyForm.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <SurveyForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <SurveyForm.Questions>
        {(~index) =>
          <fieldset>
            <legend> {`Question ${(index + 1)->Int.toString}`->React.string} </legend>

            <QuestionFields />

            <button
              type_="button"
              className="secondary"
              onClick={_ => form.arrayRemoveByIndex(Questions, index)}
            >
              {"Remove this question"->React.string}
            </button>
          </fieldset>}
      </SurveyForm.Questions>

      <button
        type_="button"
        className="secondary"
        onClick={_ => form.arrayPush(Questions, QuestionForm.empty)}
      >
        {"Add a question"->React.string}
      </button>

      <button type_="submit"> {"Publish"->React.string} </button>
    </form>
  </SurveyForm.Provider>
}
