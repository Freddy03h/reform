// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      bio: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Name, Rule.nonEmpty)])
}

// 2. The submit: goes on with what the server saved

let onSubmit = ({output, form, send}: Form.submission<Form.state>) => {
  let trimmed: Form.state = {name: output.name->String.trim, bio: output.bio->String.trim}

  Server.save(trimmed)
  ->Promise.thenResolve(() => {
    send(Saved)
    form.resetForm(~values=trimmed)
  })
  ->ignore

  None
}

// 3. The components

module UnsavedChanges = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let {isDirty} = ReForm.useStatus()

    // Asks for a confirmation before closing the tab
    React.useEffect1(() =>
      if isDirty {
        Browser.onWindow("beforeunload", Browser.preventDefault)
        Some(() => Browser.offWindow("beforeunload", Browser.preventDefault))
      } else {
        None
      }
    , [isDirty])

    <>
      <p role="status"> {(isDirty ? "Unsaved changes" : "")->React.string} </p>

      // Without values, `resetForm` goes back to the last saved ones
      <button
        type_="button" className="secondary" disabled={!isDirty} onClick={_ => form.resetForm()}
      >
        {"Cancel my changes"->React.string}
      </button>
    </>
  }
}

@react.component
let make = (~user: Form.state={name: "Ada", bio: "First programmer"}) => {
  let form = Form.useForm(~initialState=user, ~parse=Form.parse, ~onSubmit)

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
        field=Bio
        render={({value, error, handleChange}) => <>
          <label>
            {"Bio"->React.string}
            <textarea value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <UnsavedChanges />

      <button type_="submit"> {"Save"->React.string} </button>
    </form>
  </Form.Provider>
}
