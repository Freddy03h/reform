module Form = {
  module Lenses = %lenses(type state = {name: string, bio: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Name, Rule.nonEmpty)])
}

// The server trims the text: the form goes on with what it answers
let save = async ({name, bio}: Form.state) => {
  let saved: Form.state = {name: name->String.trim, bio: bio->String.trim}
  await Server.save(saved)
  saved
}

module LeaveGuard = {
  @react.component
  let make = () => {
    let {isDirty} = ReForm.useStatus()
    React.useEffect1(() =>
      if isDirty {
        Browser.onWindow("beforeunload", Browser.preventDefault)
        Some(() => Browser.offWindow("beforeunload", Browser.preventDefault))
      } else {
        None
      }
    , [isDirty])
    isDirty ? <p role="status"> {"Unsaved changes"->React.string} </p> : React.null
  }
}

module Cancel = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let {isDirty} = ReForm.useStatus()
    <Ui.Button disabled={!isDirty} onClick={() => form.resetForm()}>
      {"Cancel my changes"->React.string}
    </Ui.Button>
  }
}

@react.component
let make = (~user: Form.state={name: "Ada", bio: "First programmer"}) => {
  let form = Form.use(~initialState=user, ~parse=Form.parse, ~onSubmit=({output, form, send}) => {
    let run = async () => {
      let saved = await save(output)
      send(Saved)
      form.resetForm(~values=saved)
    }
    run()->ignore
    None
  })

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Name render={Ui.text(~label="Name")} />
      <Form.Field field=Bio render={Ui.textarea(~label="Bio")} />
      <LeaveGuard />
      <Cancel />
      <Ui.Submit />
    </form>
  </Form.Provider>
}
