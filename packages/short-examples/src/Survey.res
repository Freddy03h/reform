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

            <Fields.Button
              label="Remove this question" onClick={() => form.arrayRemoveByIndex(Questions, index)}
            />
          </fieldset>}
      </SurveyForm.Questions>

      <Fields.Button
        label="Add a question" onClick={() => form.arrayPush(Questions, QuestionForm.empty)}
      />
      <Fields.Submit label="Publish" />
    </form>
  </SurveyForm.Provider>
}
