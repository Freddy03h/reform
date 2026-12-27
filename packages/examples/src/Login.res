module Form = {
  module Lenses = %lenses(type state = {email: string, password: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Email, Rule.email), On(Password, Rule.nonEmpty)])
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={email: "", password: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Email render={Ui.text(~label="Email", ~type_="email")} />
      <Form.Field field=Password render={Ui.text(~label="Password", ~type_="password")} />
      <Ui.Submit label="Log in" />
    </form>
  </Form.Provider>
}
