// 1. The schemas that the application already has, to talk to its server

module Api = {
  // An `S.email` is a string that went through the schema: any other string is refused by the compiler
  type booking = {
    name: string,
    email: S.email,
    guests: int,
  }

  let name = S.string->S.minLength(1, ~message="Required")

  let email = S.email->S.meta({errorMessage: {format: "Not a valid email"}})

  let guests =
    S.int
    ->S.meta({errorMessage: {catchAll: "Must be a whole number"}})
    ->S.gte(1, ~message="At least one")
    ->S.lte(8, ~message="Eight at most")
}

// 2. The form

// Sury follows the standard that ReForm reads. This line says it to the compiler.
external standard: S.t<'output> => ReForm.StandardSchema.t<'input, 'output> = "%identity"

module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      email: string,
      guests: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  // An input gives a string: `S.to` converts it before the schema of the server
  let schema = S.schema((s): Api.booking => {
    name: s.matches(Api.name),
    email: s.matches(Api.email),
    guests: s.matches(S.string->S.to(Api.guests)),
  })

  let parse: Rule.t<state, Api.booking> = ReForm.StandardSchema.rule(schema->standard)
}

// 3. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={name: "", email: "", guests: "2"},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async (booking: Api.booking) => {
      await Server.save(booking)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Name
        render={({value, error, handleChange}) => <>
          <label>
            {"Name"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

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
        field=Guests
        render={({value, error, handleChange}) => <>
          <label>
            {"Guests"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <button type_="submit"> {"Book"->React.string} </button>
    </form>
  </Form.Provider>
}
