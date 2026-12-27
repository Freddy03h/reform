module Method = {
  @react.component
  let make = () => {
    let {name, value, handleChange} = PaymentForm.useField(Method)

    let choice = (~label, ~checked, method) =>
      <label className="checkbox">
        <input type_="radio" name checked onChange={_ => handleChange(method)} />
        {label->React.string}
      </label>

    let (isCard, isTransfer) = switch value {
    | Card(_) => (true, false)
    | Transfer(_) => (false, true)
    | OnDelivery => (false, false)
    }

    <>
      {choice(~label="Card", ~checked=isCard, Card(CardForm.empty))}
      {choice(~label="Bank transfer", ~checked=isTransfer, Transfer(TransferForm.empty))}
      {choice(~label="On delivery", ~checked={value == OnDelivery}, OnDelivery)}
    </>
  }
}

// "42424242" becomes "4242 4242" while typing
let spaced = number =>
  number
  ->CardForm.digits
  ->String.slice(~start=0, ~end=16)
  ->String.replaceRegExp(/(\d{4})(?=\d)/g, "$1 ")

@react.component
let make = () => {
  let form = PaymentForm.useForm(
    ~initialState={method: Card(CardForm.empty)},
    ~parse=PaymentForm.parse,
    ~onSubmit=PaymentForm.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <PaymentForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Method />

      // Only the form of the chosen method is rendered
      <PaymentForm.Card>
        <CardForm.Field
          field=Number
          render={field =>
            Fields.text(~label="Card number")({
              ...field,
              handleChange: number => field.handleChange(spaced(number)),
            })}
        />
        <CardForm.Field field=Expiry render={Fields.text(~label="Expiry", ~placeholder="09/28")} />
      </PaymentForm.Card>

      <PaymentForm.Transfer>
        <TransferForm.Field field=Iban render={Fields.text(~label="IBAN")} />
      </PaymentForm.Transfer>

      <Fields.Submit label="Pay" />
    </form>
  </PaymentForm.Provider>
}
