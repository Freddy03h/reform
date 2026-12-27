// 1. The form: the button that was pressed is one of the values

type intent = Draft | Publish

module Form = {
  module Lenses = %lenses(
    type state = {
      title: string,
      body: string,
      intent: intent,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  // A draft may be unfinished
  let parse = rules(({intent}) =>
    switch intent {
    | Draft => [On(Title, Rule.nonEmpty)]
    | Publish => [On(Title, Rule.nonEmpty), On(Body, Rule.nonEmpty)]
    }
  )
}

// 2. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={title: "", body: "", intent: Publish},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Title
        render={({value, error, handleChange}) => <>
          <label>
            {"Title"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Body
        render={({value, error, handleChange}) => <>
          <label>
            {"Text"->React.string}
            <textarea value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      // `onClick` runs before the submit, which then sees the new intent
      <button type_="submit" className="secondary" onClick={_ => form.handleChange(Intent, Draft)}>
        {"Save the draft"->React.string}
      </button>

      <button type_="submit" onClick={_ => form.handleChange(Intent, Publish)}>
        {"Publish"->React.string}
      </button>
    </form>
  </Form.Provider>
}
