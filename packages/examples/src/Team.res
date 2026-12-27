module Form = {
  module Lenses = %lenses(type state = {emails: array<string>})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(({emails}) => {
    let unique = Rule.ensure(
      email => emails->Array.filter(other => other == email)->Array.length == 1,
      "Already in the list",
    )
    [On(Emails, Rule.array(Rule.email->Rule.andThen(unique)))]
  })
}

module Emails = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    Form.useItemKeys(Emails)
    ->Array.mapWithIndex((key, index) =>
      <div className="row" key>
        <Form.Field field={EmailsAtExn(index)} render={Ui.text(~label="Email", ~type_="email")} />
        <Ui.Button label="Remove" onClick={() => form.arrayRemoveByIndex(Emails, index)}>
          {"×"->React.string}
        </Ui.Button>
      </div>
    )
    ->React.array
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={emails: ["ada@example.com", ""]},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Emails />
      <Ui.Button onClick={() => form.arrayPush(Emails, "")}>
        {"Add someone"->React.string}
      </Ui.Button>
      <Ui.Submit label="Invite" />
    </form>
  </Form.Provider>
}
