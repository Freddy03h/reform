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
      // `validate` shows the error when the user leaves the input
      <Form.Field
        field=Email
        render={({value, error, handleChange, validate}) => <>
          <label>
            {"Email"->React.string}
            <input
              type_="email"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              onBlur={_ => value == "" ? () : validate()}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Password
        render={({value, error, handleChange, validate}) => <>
          <label>
            {"Password"->React.string}
            <input
              type_="password"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              onBlur={_ => value == "" ? () : validate()}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Confirmation
        render={({value, error, handleChange, validate}) => <>
          <label>
            {"Password again"->React.string}
            <input
              type_="password"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              onBlur={_ => value == "" ? () : validate()}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Terms
        render={({value, error, handleChange}) => <>
          <label className="checkbox">
            <input type_="checkbox" checked=value onChange={_ => handleChange(!value)} />
            {"I accept the terms"->React.string}
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <button type_="submit"> {"Create my account"->React.string} </button>
    </form>
  </Form.Provider>
}
