// The inputs of an application, written once. They fit every form: what they receive depends on the
// type of the value, never on the form.

type field<'value> = ReForm.fieldInterface<'value>

let change = ReForm.Helpers.handleChange

// The name of a field is unique: it ties the label, the input and its error together
let errorId = name => `${name}-error`
let invalid = error => error == None ? #"false" : #"true"

module Error = {
  @react.component
  let make = (~id=?, ~message) =>
    <p ?id role="alert"> {message->Option.getOr("")->React.string} </p>
}

// Each function returns what `render` expects

let text = (~label, ~type_="text", ~placeholder=?, ~autoComplete=?, ~checkOnBlur=false) =>
  ({name, value, error, handleChange, validate}: field<string>) => <>
    <label htmlFor=name> {label->React.string} </label>

    <input
      id=name
      name
      type_
      value
      ?placeholder
      ?autoComplete
      ariaInvalid={invalid(error)}
      ariaDescribedby={errorId(name)}
      onChange={event => change(handleChange, event)}
      onBlur={_ => checkOnBlur && value != "" ? validate() : ()}
    />

    <Error id={errorId(name)} message=error />
  </>

let textarea = (~label) =>
  ({name, value, error, handleChange}: field<string>) => <>
    <label htmlFor=name> {label->React.string} </label>

    <textarea
      id=name
      name
      value
      ariaInvalid={invalid(error)}
      ariaDescribedby={errorId(name)}
      onChange={event => change(handleChange, event)}
    />

    <Error id={errorId(name)} message=error />
  </>

let select = (~label, ~options) =>
  ({name, value, error, handleChange}: field<string>) => <>
    <label htmlFor=name> {label->React.string} </label>

    <select
      id=name
      name
      value
      ariaInvalid={invalid(error)}
      ariaDescribedby={errorId(name)}
      onChange={event => change(handleChange, event)}
    >
      <option value=""> {"Choose…"->React.string} </option>
      {options
      ->Array.map(((value, label)) => <option key=value value> {label->React.string} </option>)
      ->React.array}
    </select>

    <Error id={errorId(name)} message=error />
  </>

let checkbox = (~label) =>
  ({value, error, handleChange}: field<bool>) => <>
    <label className="checkbox">
      <input type_="checkbox" checked=value onChange={_ => handleChange(!value)} />
      {label->React.string}
    </label>

    <Error message=error />
  </>

// A component, when the input needs hooks
module Password = {
  @react.component
  let make = (~field: field<string>, ~label) => {
    let (isVisible, setVisible) = React.useState(() => false)

    <>
      {text(~label, ~type_=isVisible ? "text" : "password")(field)}

      <button
        type_="button" className="secondary" onClick={_ => setVisible(isVisible => !isVisible)}
      >
        {(isVisible ? "Hide" : "Show")->React.string}
      </button>
    </>
  }
}

// Anything but a submit
module Button = {
  @react.component
  let make = (~label, ~type_="button", ~ariaLabel=?, ~disabled=false, ~onClick) =>
    <button type_ className="secondary" ?ariaLabel disabled onClick={_ => onClick()}>
      {label->React.string}
    </button>
}

// A submit button for every form: `useStatus` does not depend on the values
module Submit = {
  @react.component
  let make = (~label, ~sending="Sending…", ~saved="Saved", ~onClick=() => ()) => {
    let {formState} = ReForm.useStatus()

    <>
      <button type_="submit" disabled={formState == Submitting} onClick={_ => onClick()}>
        {(formState == Submitting ? sending : label)->React.string}
      </button>

      {switch formState {
      | Valid => <p role="status"> {saved->React.string} </p>
      | SubmitFailed(message) =>
        <Error message={Some(message->Option.getOr("Something went wrong"))} />
      | Pristine | Dirty | Submitting | Errored => React.null
      }}
    </>
  }
}
