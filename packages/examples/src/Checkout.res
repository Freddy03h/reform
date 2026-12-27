module SameAddress = {
  @react.component
  let make = () => {
    let {value, handleChange} = CheckoutForm.useField(Billing)

    <label className="checkbox">
      <input
        type_="checkbox"
        checked={value == None}
        onChange={_ => handleChange(value == None ? Some(AddressForm.empty) : None)}
      />
      {"Bill to the same address"->React.string}
    </label>
  }
}

@react.component
let make = () => {
  let form = CheckoutForm.useForm(
    ~initialState={shipping: AddressForm.empty, billing: None},
    ~parse=CheckoutForm.parse,
    ~onSubmit=CheckoutForm.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <CheckoutForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <fieldset>
        <legend> {"Shipping address"->React.string} </legend>

        <CheckoutForm.Shipping>
          <AddressFields />
        </CheckoutForm.Shipping>
      </fieldset>

      <SameAddress />

      // Renders nothing when the value is None
      <CheckoutForm.Billing>
        <fieldset>
          <legend> {"Billing address"->React.string} </legend>
          <AddressFields />
        </fieldset>
      </CheckoutForm.Billing>

      <button type_="submit"> {"Order"->React.string} </button>
    </form>
  </CheckoutForm.Provider>
}
