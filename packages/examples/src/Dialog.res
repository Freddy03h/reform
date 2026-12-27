// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      email: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Email, Rule.email)])
}

// 2. The submit: `post` calls back when it is done, and returns the function that cancels it

let onSubmit = ({output, send}: Form.submission<Form.state>) => {
  let cancel = Server.post(output, ~onDone=() => send(Saved))

  // ReForm calls it when the form is reset, or leaves the page before the answer
  Some(cancel)
}

// 3. The components

module Status = {
  @react.component
  let make = () => {
    let {formState} = ReForm.useStatus()

    switch formState {
    | Submitting => <p role="status"> {"Sending… close to cancel"->React.string} </p>
    | Valid => <p role="status"> {"Invited"->React.string} </p>
    | Pristine | Dirty | Errored | SubmitFailed(_) => React.null
    }
  }
}

module Invitation = {
  @react.component
  let make = () => {
    let form = Form.useForm(~initialState={email: ""}, ~parse=Form.parse, ~onSubmit)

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

        <Status />

        <button type_="submit"> {"Invite"->React.string} </button>
      </form>
    </Form.Provider>
  }
}

@react.component
let make = () => {
  let (isOpen, setOpen) = React.useState(() => true)

  <>
    <button type_="button" className="secondary" onClick={_ => setOpen(isOpen => !isOpen)}>
      {(isOpen ? "Close" : "Invite someone")->React.string}
    </button>

    {isOpen ? <Invitation /> : React.null}
  </>
}
