// 1. The form: what the user types, and what makes it valid

module Form = {
  module Lenses = %lenses(
    type state = {
      email: string,
      password: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Email, Rule.email), On(Password, Rule.nonEmpty)])
}

// 2. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={email: "", password: ""},
    ~parse=Form.parse,
    // Only runs when every rule accepts the values
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  // `Provider` gives the form to every `Field` inside it
  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Email
        render={({value, error, handleChange}) => <>
          <label>
            {"Email"->React.string}
            <input
              type_="email"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Password
        render={({value, error, handleChange}) => <>
          <label>
            {"Password"->React.string}
            <input
              type_="password"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <button type_="submit"> {"Log in"->React.string} </button>
    </form>
  </Form.Provider>
}
