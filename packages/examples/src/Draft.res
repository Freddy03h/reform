// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      note: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Note, Rule.nonEmpty)])
}

let key = "reform-example-draft"

// 2. The submit

let onSubmit = ({output, form, send}: Form.submission<Form.state>) => {
  Server.save(output)
  ->Promise.thenResolve(() => {
    send(Saved)
    Browser.Storage.remove(key)
    form.resetForm(~values={note: ""})
  })
  ->ignore

  None
}

// 3. The components

// Any component of the form can follow the values: ReForm needs no option for that
module Autosave = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let {note} = form.values
    let (isKept, setKept) = React.useState(() => false)

    // Finds the draft of the last visit
    React.useEffect0(() => {
      Browser.Storage.get(key)->Option.forEach(draft => form.handleChange(Note, draft))
      None
    })

    // Keeps the note once the user stops typing
    React.useEffect1(() => {
      setKept(_ => false)

      let timer = setTimeout(() =>
        if form.isDirty {
          Browser.Storage.set(key, note)
          setKept(_ => true)
        } else {
          Browser.Storage.remove(key)
        }
      , 500)

      Some(() => clearTimeout(timer))
    }, [note])

    <p role="status"> {(isKept ? "Draft kept in this browser" : "")->React.string} </p>
  }
}

@react.component
let make = () => {
  let form = Form.useForm(~initialState={note: ""}, ~parse=Form.parse, ~onSubmit)

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Note
        render={({value, error, handleChange}) => <>
          <label>
            {"Note"->React.string}
            <textarea value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Autosave />

      <button type_="submit"> {"Publish"->React.string} </button>
    </form>
  </Form.Provider>
}
