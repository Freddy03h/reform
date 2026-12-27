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
      <Form.Field field=Title render={Fields.text(~label="Title")} />
      <Form.Field field=Body render={Fields.textarea(~label="Text")} />

      // `onClick` runs before the submit, which then sees the new intent
      <Fields.Button
        type_="submit" label="Save the draft" onClick={() => form.handleChange(Intent, Draft)}
      />
      <Fields.Submit label="Publish" onClick={() => form.handleChange(Intent, Publish)} />
    </form>
  </Form.Provider>
}
