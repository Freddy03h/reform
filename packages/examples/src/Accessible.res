// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      email: string,
      reason: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty->Rule.withError("Enter your name")),
    On(Email, Rule.email->Rule.withError("Enter an email, like ada@example.com")),
    On(Reason, Rule.nonEmpty->Rule.withError("Say why you write")),
  ])
}

// 2. The components

let focus = name => Browser.byId(name)->Option.forEach(Browser.focus)

// The name of a field is unique: it ties the label, the input and its error together
module Input = {
  @react.component
  let make = (~field: ReForm.fieldInterface<string>, ~label, ~autoComplete=?) => {
    let {name, value, error, handleChange} = field
    let errorId = `${name}-error`

    <>
      <label htmlFor=name> {label->React.string} </label>

      <input
        id=name
        name
        value
        ?autoComplete
        ariaInvalid={error == None ? #"false" : #"true"}
        ariaDescribedby=errorId
        onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
      />

      <p id=errorId role="alert"> {error->Option.getOr("")->React.string} </p>
    </>
  }
}

// Every visible error, with a link to its input
module Errors = {
  @react.component
  let make = () => {
    let errors = ReForm.useErrors()

    let link = ({name, message}: ReForm.fieldError) =>
      <li key=name>
        <a
          href={`#${name}`}
          onClick={event => {
            ReactEvent.Mouse.preventDefault(event)
            focus(name)
          }}
        >
          {message->React.string}
        </a>
      </li>

    if errors->Array.length > 1 {
      <nav className="summary" ariaLabel="Errors">
        <ul> {errors->Array.map(link)->React.array} </ul>
      </nav>
    } else {
      React.null
    }
  }
}

let focusFirstError = (form: Form.api) =>
  form.getErrors()->Array.get(0)->Option.forEach(({name}) => focus(name))

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={name: "", email: "", reason: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
    // A rule refused the input
    ~onSubmitFail=focusFirstError,
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Errors />

      <Form.Field field=Name render={field => <Input field label="Name" autoComplete="name" />} />
      <Form.Field
        field=Email render={field => <Input field label="Email" autoComplete="email" />}
      />
      <Form.Field field=Reason render={field => <Input field label="Reason" />} />

      <button type_="submit"> {"Send"->React.string} </button>
    </form>
  </Form.Provider>
}
