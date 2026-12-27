// 1. The form

module File = Browser.File

module Form = {
  module Lenses = %lenses(
    type state = {
      title: string,
      file: option<File.t>,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let isImage = Rule.ensure(file => file->File.type_->String.startsWith("image/"), "Not an image")
  let isLight = Rule.ensure(file => file->File.size <= 1_000_000, "1 MB at most")

  // `required` refuses None: what is sent always has a file
  let parse = parser((_, {check}) => {
    let title = check(Title, Rule.nonEmpty)
    let file = check(File, Rule.required->Rule.andThen(isImage)->Rule.andThen(isLight))

    switch (title, file) {
    | (Some(title), Some(file)) => Some((title, file))
    | _ => None
    }
  })
}

// 2. The components

module Picture = {
  @react.component
  let make = () => {
    let {value, error, handleChange, validate} = Form.useField(File)

    let onChange = event => {
      let files: array<File.t> = Array.fromArrayLike((event->ReactEvent.Form.target)["files"])
      handleChange(files->Array.get(0))

      // A wrong file is worth saying at once
      validate()
    }

    <>
      <label>
        {"Picture"->React.string}
        <input type_="file" accept="image/*" onChange />
      </label>
      <p role="alert"> {error->Option.getOr("")->React.string} </p>

      {switch value {
      | Some(file) =>
        <p> {`${file->File.name}, ${file->File.size->Int.toString} bytes`->React.string} </p>
      | None => React.null
      }}
    </>
  }
}

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={title: "", file: None},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async ((title, file)) => {
      await Server.save({"title": title, "file": file->File.name})
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Title
        render={({value, error, handleChange}) => <>
          <label>
            {"Title"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Picture />

      <button type_="submit"> {"Upload"->React.string} </button>
    </form>
  </Form.Provider>
}
