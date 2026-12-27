module File = Browser.File

module Form = {
  module Lenses = %lenses(type state = {title: string, file: option<File.t>})
  include Lenses
  include ReForm.Make(Lenses)

  let isImage = Rule.ensure(file => file->File.type_->String.startsWith("image/"), "Not an image")
  let isLight = Rule.ensure(file => file->File.size <= 1_000_000, "1 MB at most")

  // Refuses `None`: what is sent always has a file
  let parse = parser((_, {check}) =>
    switch (
      check(Title, Rule.nonEmpty),
      check(File, Rule.required->Rule.andThen(isImage)->Rule.andThen(isLight)),
    ) {
    | (Some(title), Some(file)) => Some((title, file))
    | _ => None
    }
  )
}

module Picker = {
  @react.component
  let make = () => {
    let {name, value, error, handleChange, validate} = Form.useField(File)
    <Ui.Frame name label="Picture" ?error>
      <input
        id=name
        name
        type_="file"
        accept="image/*"
        ariaInvalid={Ui.invalid(error)}
        ariaDescribedby=?{Ui.describedBy(name, error)}
        onChange={event => {
          let files: array<File.t> = Array.fromArrayLike((event->ReactEvent.Form.target)["files"])
          handleChange(files->Array.get(0))
          // A wrong file is worth saying at once
          validate()
        }}
      />
      {value->Option.mapOr(React.null, file =>
        <p> {`${file->File.name}, ${file->File.size->Int.toString} bytes`->React.string} </p>
      )}
    </Ui.Frame>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={title: "", file: None},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async ((title, file)) => {
      await Server.save({"title": title, "file": file->File.name})
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Title render={Ui.text(~label="Title")} />
      <Picker />
      <Ui.Submit label="Upload" />
    </form>
  </Form.Provider>
}
