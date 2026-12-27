module Form = {
  module Lenses = %lenses(type state = {note: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Note, Rule.nonEmpty)])
}

let key = "reform-example-draft"

// Any component of the form can watch the values: autosave needs no option of the library
module Autosave = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let note = Form.useWatch(form, ({note}) => note)
    let (kept, setKept) = React.useState(() => false)

    React.useEffect0(() => {
      Browser.Storage.get(key)->Option.forEach(draft => form.handleChange(Note, draft))
      None
    })

    React.useEffect1(() => {
      setKept(_ => false)
      let timer = setTimeout(() =>
        if form.getStatus().isDirty {
          Browser.Storage.set(key, note)
          setKept(_ => true)
        }
      , 500)
      Some(() => clearTimeout(timer))
    }, [note])

    <p role="status"> {(kept ? "Draft kept in this browser" : "")->React.string} </p>
  }
}

@react.component
let make = () => {
  let form = Form.use(~initialState={note: ""}, ~parse=Form.parse, ~onSubmit=({
    output,
    form,
    send,
  }) => {
    let run = async () => {
      await Server.save(output)
      send(Saved)
      Browser.Storage.remove(key)
      form.resetForm(~values={note: ""})
    }
    run()->ignore
    None
  })

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Note render={Ui.textarea(~label="Note")} />
      <Autosave />
      <Ui.Submit label="Publish" />
    </form>
  </Form.Provider>
}
