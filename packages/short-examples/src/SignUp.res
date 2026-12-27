// 1. The form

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
  let accepted = Rule.ensure(terms => terms, "Please accept the terms")

  // The rules receive the values: one field can be compared with another
  let parse = rules(({password}) => [
    On(Email, Rule.email),
    On(Password, longEnough),
    On(Confirmation, Rule.ensure(value => value == password, "The passwords differ")),
    On(Terms, accepted),
  ])
}

// 2. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={email: "", password: "", confirmation: "", terms: false},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async ({email, password}: Form.state) => {
      await Server.save({"email": email, "password": password})
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Email render={Fields.text(~label="Email", ~type_="email", ~checkOnBlur=true)}
      />
      <Form.Field
        field=Password render={Fields.text(~label="Password", ~type_="password", ~checkOnBlur=true)}
      />
      <Form.Field
        field=Confirmation
        render={Fields.text(~label="Password again", ~type_="password", ~checkOnBlur=true)}
      />
      <Form.Field field=Terms render={Fields.checkbox(~label="I accept the terms")} />

      <Fields.Submit label="Create my account" />
    </form>
  </Form.Provider>
}
