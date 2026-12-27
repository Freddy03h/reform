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

// A single use for now: it stays here until another form needs it
module Picture = {
  @react.component
  let make = () => {
    let {name, value, error, handleChange, validate} = Form.useField(File)

    let onChange = event => {
      let files: array<File.t> = Array.fromArrayLike((event->ReactEvent.Form.target)["files"])
      handleChange(files->Array.get(0))

      // A wrong file is worth saying at once
      validate()
    }

    <>
      <label htmlFor=name> {"Picture"->React.string} </label>
      <input id=name type_="file" accept="image/*" onChange />
      <Fields.Error message=error />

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
      <Form.Field field=Title render={Fields.text(~label="Title")} />

      <Picture />

      <Fields.Submit label="Upload" />
    </form>
  </Form.Provider>
}
