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

module Invitation = {
  @react.component
  let make = () => {
    let form = Form.useForm(~initialState={email: ""}, ~parse=Form.parse, ~onSubmit)

    <Form.Provider value=form>
      <form onSubmit=form.onSubmit noValidate=true>
        <Form.Field field=Email render={Fields.text(~label="Email", ~type_="email")} />

        <Fields.Submit label="Invite" sending="Sending… close to cancel" saved="Invited" />
      </form>
    </Form.Provider>
  }
}

@react.component
let make = () => {
  let (isOpen, setOpen) = React.useState(() => true)

  <>
    <Fields.Button
      label={isOpen ? "Close" : "Invite someone"} onClick={() => setOpen(isOpen => !isOpen)}
    />

    {isOpen ? <Invitation /> : React.null}
  </>
}
