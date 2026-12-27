// The inputs of a question

module Choices = {
  @react.component
  let make = () => {
    let form = QuestionForm.useFormExn()

    QuestionForm.useItemKeys(Choices)
    ->Array.mapWithIndex((key, index) =>
      <div className="row" key>
        <div>
          <QuestionForm.Field
            field={ChoicesAtExn(index)}
            render={Fields.text(~label=`Choice ${(index + 1)->Int.toString}`)}
          />
        </div>

        <Fields.Button
          label="×" ariaLabel="Remove" onClick={() => form.arrayRemoveByIndex(Choices, index)}
        />
      </div>
    )
    ->React.array
  }
}

@react.component
let make = () => {
  let form = QuestionForm.useFormExn()

  <>
    <QuestionForm.Field field=Title render={Fields.text(~label="Question")} />

    <Choices />

    <QuestionForm.Field field=Choices render={({error}) => <Fields.Error message=error />} />

    <Fields.Button label="Add a choice" onClick={() => form.arrayPush(Choices, "")} />
  </>
}
