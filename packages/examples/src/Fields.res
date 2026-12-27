// The inputs of an application, written once. They fit every form: what they receive depends on the
// type of the value, never on the form.

// A function that returns what `render` expects
let text = (~label, ~type_="text") =>
  ({name, value, error, handleChange}: ReForm.fieldInterface<string>) => <>
    <label htmlFor=name> {label->React.string} </label>

    <input
      id=name type_ value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
    />

    <p role="alert"> {error->Option.getOr("")->React.string} </p>
  </>

// A component, when the input needs hooks
module Password = {
  @react.component
  let make = (~field: ReForm.fieldInterface<string>, ~label) => {
    let {name, value, error, handleChange} = field
    let (isVisible, setVisible) = React.useState(() => false)

    <>
      <label htmlFor=name> {label->React.string} </label>

      <input
        id=name
        type_={isVisible ? "text" : "password"}
        value
        onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
      />

      <button
        type_="button" className="secondary" onClick={_ => setVisible(isVisible => !isVisible)}
      >
        {(isVisible ? "Hide" : "Show")->React.string}
      </button>

      <p role="alert"> {error->Option.getOr("")->React.string} </p>
    </>
  }
}

// A submit button for every form: `useStatus` does not depend on the values
module Submit = {
  @react.component
  let make = (~label) => {
    let {formState} = ReForm.useStatus()

    <>
      <button type_="submit" disabled={formState == Submitting}>
        {(formState == Submitting ? "Sending…" : label)->React.string}
      </button>

      {switch formState {
      | Valid => <p role="status"> {"Saved"->React.string} </p>
      | SubmitFailed(message) =>
        <p role="alert"> {message->Option.getOr("Something went wrong")->React.string} </p>
      | Pristine | Dirty | Submitting | Errored => React.null
      }}
    </>
  }
}
