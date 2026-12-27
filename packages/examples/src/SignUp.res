module Form = {
  module Lenses = %lenses(
    type state = {
      email: string,
      password: string,
      confirmation: string,
      terms: bool,
    }
  )
  include Lenses
  include ReForm.Make(Lenses)

  let longEnough = Rule.ensure(password => password->String.length >= 8, "At least 8 characters")

  let parse = rules(({password}) => [
    On(Email, Rule.email),
    On(Password, longEnough),
    On(Confirmation, Rule.ensure(value => value == password, "The passwords differ")),
    On(Terms, Rule.ensure(accepted => accepted, "Please accept the terms")),
  ])
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={email: "", password: "", confirmation: "", terms: false},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async ({email, password}: Form.state) => {
      await Server.save({"email": email, "password": password})
      Ok()
    }),
  )
  let password = Ui.text(~type_="password", ~autoComplete="new-password", ~checkOnBlur=true, ...)

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Email render={Ui.text(~label="Email", ~type_="email", ~checkOnBlur=true)} />
      <Form.Field field=Password render={password(~label="Password")} />
      <Form.Field field=Confirmation render={password(~label="Password again")} />
      <Form.Field field=Terms render={Ui.checkbox(~label="I accept the terms")} />
      <Ui.Submit label="Create my account" />
    </form>
  </Form.Provider>
}
