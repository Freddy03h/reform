module Method = {
  @react.component
  let make = () => {
    let {value, handleChange} = PaymentForm.useField(Method)

    let (isCard, isTransfer) = switch value {
    | Card(_) => (true, false)
    | Transfer(_) => (false, true)
    | OnDelivery => (false, false)
    }

    <>
      <label className="checkbox">
        <input
          type_="radio"
          name="method"
          checked={isCard}
          onChange={_ => handleChange(Card(CardForm.empty))}
        />
        {"Card"->React.string}
      </label>

      <label className="checkbox">
        <input
          type_="radio"
          name="method"
          checked={isTransfer}
          onChange={_ => handleChange(Transfer(TransferForm.empty))}
        />
        {"Bank transfer"->React.string}
      </label>

      <label className="checkbox">
        <input
          type_="radio"
          name="method"
          checked={value == OnDelivery}
          onChange={_ => handleChange(OnDelivery)}
        />
        {"On delivery"->React.string}
      </label>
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
          render={({value, error, handleChange}) => <>
            <label>
              {"Card number"->React.string}
              <input
                type_="text"
                value
                onChange={event =>
                  ReForm.Helpers.handleChange(number => handleChange(spaced(number)), event)}
              />
            </label>
            <p role="alert"> {error->Option.getOr("")->React.string} </p>
          </>}
        />

        <CardForm.Field
          field=Expiry
          render={({value, error, handleChange}) => <>
            <label>
              {"Expiry"->React.string}
              <input
                type_="text"
                value
                onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
                placeholder="09/28"
              />
            </label>
            <p role="alert"> {error->Option.getOr("")->React.string} </p>
          </>}
        />
      </PaymentForm.Card>

      <PaymentForm.Transfer>
        <TransferForm.Field
          field=Iban
          render={({value, error, handleChange}) => <>
            <label>
              {"IBAN"->React.string}
              <input
                type_="text"
                value
                onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              />
            </label>
            <p role="alert"> {error->Option.getOr("")->React.string} </p>
          </>}
        />
      </PaymentForm.Transfer>

      <button type_="submit"> {"Pay"->React.string} </button>
    </form>
  </PaymentForm.Provider>
}
