module Form = {
  module Lenses = %lenses(type state = {email: string, message: string})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {email: "", message: ""}
  let parse = rules(_ => [On(Email, Rule.email), On(Message, Rule.nonEmpty)])
}

// The server has its own rules, and answers like ours do
let post = async (values: Form.state) => {
  await Server.save(values)
  if values.message->String.includes("http") {
    ReForm.Rule.error("Our spam filter refused this message")
  } else if values.email->String.endsWith("@example.org") {
    Error([Form.issue(Email, "This domain does not receive emails")])
  } else {
    Ok()
  }
}

@react.component
let make = () => {
  let (sent, setSent) = React.useState(() => 0)
  let form = Form.use(~initialState=Form.empty, ~parse=Form.parse, ~onSubmit=({
    output,
    form,
    send,
  }) => {
    let run = async () => {
      switch await post(output) {
      | Ok() =>
        send(Saved)
        form.resetForm(~values=Form.empty)
        setSent(sent => sent + 1)
      | Error(issues) => send(Refused(issues))
      }
    }
    run()->ignore
    None
  })

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Email render={Ui.text(~label="Email", ~placeholder="me@example.org")} />
      <Form.Field field=Message render={Ui.textarea(~label="Message")} />
      <Ui.Submit label="Send" />
      <p role="status"> {`Messages sent: ${sent->Int.toString}`->React.string} </p>
    </form>
  </Form.Provider>
}
