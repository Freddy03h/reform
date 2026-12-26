// The inputs shared by every example. ReForm does not come with any: write yours once, with your
// own design, and use them in every form.
type field<'value> = ReForm.fieldInterface<'value>

let valueOf = event => (event->ReactEvent.Form.target)["value"]

module Frame = {
  // The name of the field ties the label, the input and the error together
  @react.component
  let make = (~name, ~label, ~error=?, ~children) =>
    <div className="field">
      <label htmlFor=name> {label->React.string} </label>
      {children}
      {error->Option.mapOr(React.null, error =>
        <p className="field-error" id={`${name}-error`} role="alert"> {error->React.string} </p>
      )}
    </div>
}

let invalid = error => error == None ? #"false" : #"true"
let describedBy = (name, error) => error->Option.map(_ => `${name}-error`)

let text = (~label, ~type_="text", ~placeholder=?, ~autoComplete=?, ~checkOnBlur=false) =>
  ({name, value, error, handleChange, validate}: field<string>) =>
    <Frame name label ?error>
      <input
        id=name
        name
        type_
        value
        ?placeholder
        ?autoComplete
        ariaInvalid={invalid(error)}
        ariaDescribedby=?{describedBy(name, error)}
        onChange={event => handleChange(valueOf(event))}
        onBlur={_ => checkOnBlur && value != "" ? validate() : ()}
      />
    </Frame>

let textarea = (~label) =>
  ({name, value, error, handleChange}: field<string>) =>
    <Frame name label ?error>
      <textarea
        id=name
        name
        rows=3
        value
        ariaInvalid={invalid(error)}
        ariaDescribedby=?{describedBy(name, error)}
        onChange={event => handleChange(valueOf(event))}
      />
    </Frame>

let select = (~label, ~options, ~placeholder="Choose…") =>
  ({name, value, error, handleChange}: field<string>) =>
    <Frame name label ?error>
      <select
        id=name
        name
        value
        ariaInvalid={invalid(error)}
        ariaDescribedby=?{describedBy(name, error)}
        onChange={event => handleChange(valueOf(event))}
      >
        <option value=""> {placeholder->React.string} </option>
        {options
        ->Array.map(((value, label)) => <option key=value value> {label->React.string} </option>)
        ->React.array}
      </select>
    </Frame>

let checkbox = (~label) =>
  ({name, value, error, handleChange}: field<bool>) =>
    <div className="field">
      <label className="checkbox">
        <input
          id=name
          name
          type_="checkbox"
          checked=value
          ariaInvalid={invalid(error)}
          ariaDescribedby=?{describedBy(name, error)}
          onChange={_ => handleChange(!value)}
        />
        {label->React.string}
      </label>
      {error->Option.mapOr(React.null, error =>
        <p className="field-error" id={`${name}-error`} role="alert"> {error->React.string} </p>
      )}
    </div>

module Button = {
  @react.component
  let make = (~onClick, ~disabled=false, ~label=?, ~children) =>
    <button type_="button" className="secondary" disabled ariaLabel=?label onClick={_ => onClick()}>
      {children}
    </button>
}

// Works in any form: the status does not depend on the type of the values
module Submit = {
  @react.component
  let make = (~label="Save") => {
    let {formState} = ReForm.useStatus()
    <div className="submit">
      <button type_="submit" disabled={formState == Submitting}>
        {(formState == Submitting ? "Sending…" : label)->React.string}
      </button>
      {switch formState {
      | SubmitFailed(message) =>
        <p className="field-error" role="alert">
          {message->Option.getOr("Something went wrong")->React.string}
        </p>
      | Valid => <p className="saved" role="status"> {"Saved"->React.string} </p>
      | Dirty | Submitting | Pristine | Errored => React.null
      }}
    </div>
  }
}
