module SameAddress = {
  @react.component
  let make = () => {
    let {value, handleChange} as field = CheckoutForm.useField(Billing)

    // The same checkbox as for a field that holds a bool
    Fields.checkbox(~label="Bill to the same address")({
      ...field,
      value: value == None,
      handleChange: isSame => handleChange(isSame ? None : Some(AddressForm.empty)),
    })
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

      <Fields.Submit label="Order" />
    </form>
  </CheckoutForm.Provider>
}
