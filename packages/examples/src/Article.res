type intent = Draft | Publish

module Form = {
  module Lenses = %lenses(type state = {title: string, body: string, intent: intent})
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

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={title: "", body: "", intent: Publish},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Title render={Ui.text(~label="Title")} />
      <Form.Field field=Body render={Ui.textarea(~label="Text")} />
      // Runs before the submit of the form, which then sees the new intent
      <button type_="submit" className="secondary" onClick={_ => form.handleChange(Intent, Draft)}>
        {"Save the draft"->React.string}
      </button>
      <button type_="submit" onClick={_ => form.handleChange(Intent, Publish)}>
        {"Publish"->React.string}
      </button>
    </form>
  </Form.Provider>
}
