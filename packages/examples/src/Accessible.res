module Form = {
  module Lenses = %lenses(type state = {name: string, email: string, reason: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty->Rule.withError("Enter your name")),
    On(Email, Rule.email->Rule.withError("Enter an email, like ada@example.com")),
    On(Reason, Rule.nonEmpty->Rule.withError("Say why you write")),
  ])
}

let focus = name => Browser.byId(name)->Option.forEach(Browser.focus)

module Errors = {
  @react.component
  let make = () => {
    let errors = ReForm.useErrors()
    errors->Array.length < 2
      ? React.null
      : <nav className="summary" ariaLabel="Errors">
          <ul>
            {errors
            ->Array.map(({name, message}) =>
              <li key=name>
                <a
                  href={`#${name}`}
                  onClick={event => {
                    ReactEvent.Mouse.preventDefault(event)
                    focus(name)
                  }}
                >
                  {message->React.string}
                </a>
              </li>
            )
            ->React.array}
          </ul>
        </nav>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={name: "", email: "", reason: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
    ~onSubmitFail=form => form.getErrors()->Array.get(0)->Option.forEach(({name}) => focus(name)),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Errors />
      <Form.Field field=Name render={Ui.text(~label="Name", ~autoComplete="name")} />
      <Form.Field field=Email render={Ui.text(~label="Email", ~autoComplete="email")} />
      <Form.Field field=Reason render={Ui.textarea(~label="Reason")} />
      <Ui.Submit label="Send" />
    </form>
  </Form.Provider>
}
