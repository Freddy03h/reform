// The inputs of an address. They belong to the address that surrounds them.

@react.component
let make = () => <>
  <AddressForm.Field field=Street render={Fields.text(~label="Street")} />
  <AddressForm.Field field=City render={Fields.text(~label="City")} />
</>
