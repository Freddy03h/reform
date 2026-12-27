// The inputs of an address. They belong to the address that surrounds them.

@react.component
let make = () => <>
  <AddressForm.Field
    field=Street
    render={({value, error, handleChange}) => <>
      <label>
        {"Street"->React.string}
        <input
          type_="text" value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
        />
      </label>
      <p role="alert"> {error->Option.getOr("")->React.string} </p>
    </>}
  />

  <AddressForm.Field
    field=City
    render={({value, error, handleChange}) => <>
      <label>
        {"City"->React.string}
        <input
          type_="text" value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
        />
      </label>
      <p role="alert"> {error->Option.getOr("")->React.string} </p>
    </>}
  />
</>
