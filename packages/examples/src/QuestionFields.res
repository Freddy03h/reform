// The inputs of a question

module Choices = {
  @react.component
  let make = () => {
    let form = QuestionForm.useFormExn()

    QuestionForm.useItemKeys(Choices)
    ->Array.mapWithIndex((key, index) =>
      <div className="row" key>
        <QuestionForm.Field
          field={ChoicesAtExn(index)}
          render={({value, error, handleChange}) =>
            <div>
              <label>
                {`Choice ${(index + 1)->Int.toString}`->React.string}
                <input
                  type_="text"
                  value
                  onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
                />
              </label>
              <p role="alert"> {error->Option.getOr("")->React.string} </p>
            </div>}
        />

        <button
          type_="button"
          className="secondary"
          ariaLabel="Remove"
          onClick={_ => form.arrayRemoveByIndex(Choices, index)}
        >
          {"×"->React.string}
        </button>
      </div>
    )
    ->React.array
  }
}

@react.component
let make = () => {
  let form = QuestionForm.useFormExn()

  <>
    <QuestionForm.Field
      field=Title
      render={({value, error, handleChange}) => <>
        <label>
          {"Question"->React.string}
          <input
            type_="text" value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
          />
        </label>
        <p role="alert"> {error->Option.getOr("")->React.string} </p>
      </>}
    />

    <Choices />

    <QuestionForm.Field
      field=Choices
      render={({error}) => <p role="alert"> {error->Option.getOr("")->React.string} </p>}
    />

    <button type_="button" className="secondary" onClick={_ => form.arrayPush(Choices, "")}>
      {"Add a choice"->React.string}
    </button>
  </>
}
