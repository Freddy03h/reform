// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      email: string,
      message: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let empty = {email: "", message: ""}

  let parse = rules(_ => [On(Email, Rule.email), On(Message, Rule.nonEmpty)])
}

// 2. The submit: a side effect, that ends with `send`

let onSubmit = ({output, form, send}: Form.submission<Form.state>) => {
  Server.contact(output.email, output.message)
  ->Promise.thenResolve(answer =>
    switch answer {
    | Server.Received =>
      send(Saved)
      form.resetForm(~values=Form.empty)

    // An error on a field
    | UnknownDomain => send(Refused([Form.issue(Email, "This domain does not receive emails")]))

    // An error on the whole form
    | Spam => send(Failed("Our spam filter refused this message"))
    }
  )
  ->ignore

  None
}

// 3. The components

// Works in any form: the status does not depend on the values
module Status = {
  @react.component
  let make = () => {
    let {formState} = ReForm.useStatus()

    switch formState {
    | Submitting => <p role="status"> {"Sending…"->React.string} </p>
    | SubmitFailed(message) =>
      <p role="alert"> {message->Option.getOr("Something went wrong")->React.string} </p>
    | Pristine | Dirty | Errored | Valid => React.null
    }
  }
}

@react.component
let make = () => {
  let form = Form.useForm(~initialState=Form.empty, ~parse=Form.parse, ~onSubmit)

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
              placeholder="me@example.org"
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Message
        render={({value, error, handleChange}) => <>
          <label>
            {"Message"->React.string}
            <textarea value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Status />

      <button type_="submit"> {"Send"->React.string} </button>
    </form>
  </Form.Provider>
}
