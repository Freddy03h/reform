module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      email: string,
      password: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty),
    On(Email, Rule.email),
    On(Password, Rule.nonEmpty),
  ])
}

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={name: "", email: "", password: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Name render={Fields.text(~label="Name")} />
      <Form.Field field=Email render={Fields.text(~label="Email", ~type_="email")} />
      <Form.Field field=Password render={field => <Fields.Password field label="Password" />} />

      <Fields.Submit label="Save" />
    </form>
  </Form.Provider>
}
