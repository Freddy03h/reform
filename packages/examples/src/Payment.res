module Card = {
  module Lenses = %lenses(type state = {number: string, expiry: string})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {number: "", expiry: ""}
  let digits = number => number->String.replaceRegExp(/\D/g, "")
  // "42424242" becomes "4242 4242" while typing
  let spaced = number =>
    number->digits->String.slice(~start=0, ~end=16)->String.replaceRegExp(/(\d{4})(?=\d)/g, "$1 ")

  let parse = rules(_ => [
    On(Number, Rule.ensure(number => number->digits->String.length == 16, "16 digits expected")),
    On(Expiry, Rule.ensure(expiry => /^\d\d\/\d\d$/->RegExp.test(expiry), "MM/YY expected")),
  ])
}

module Transfer = {
  module Lenses = %lenses(type state = {iban: string})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {iban: ""}
  let parse = rules(_ => [On(Iban, Rule.nonEmpty)])
}

// Each case only holds its own fields: a card without a number cannot be sent as a transfer
type method = Card(Card.state) | Transfer(Transfer.state) | OnDelivery

module Form = {
  module Lenses = %lenses(type state = {method: method})
  include Lenses
  include ReForm.Make(Lenses)

  let method = method =>
    switch method {
    | Card(card) => Card.parse(card)->Result.map(card => Card(card))
    | Transfer(transfer) => Transfer.parse(transfer)->Result.map(transfer => Transfer(transfer))
    | OnDelivery => Ok(OnDelivery)
    }
  let parse = rules(_ => [On(Method, method)])

  module NestedCard = {
    let make = nestedCaseField(
      Method,
      ~get=method =>
        switch method {
        | Card(card) => Some(card)
        | Transfer(_) | OnDelivery => None
        },
      ~set=card => Card(card),
      Card.nested,
    )
  }
  module NestedTransfer = {
    let make = nestedCaseField(
      Method,
      ~get=method =>
        switch method {
        | Transfer(transfer) => Some(transfer)
        | Card(_) | OnDelivery => None
        },
      ~set=transfer => Transfer(transfer),
      Transfer.nested,
    )
  }
}

module Choice = {
  @react.component
  let make = () => {
    let {value, handleChange} = Form.useField(Method)
    let radio = (label, checked, method) =>
      <label className="checkbox">
        <input type_="radio" name="method" checked onChange={_ => handleChange(method)} />
        {label->React.string}
      </label>

    <div className="field">
      {radio(
        "Card",
        switch value {
        | Card(_) => true
        | _ => false
        },
        Card(Card.empty),
      )}
      {radio(
        "Bank transfer",
        switch value {
        | Transfer(_) => true
        | _ => false
        },
        Transfer(Transfer.empty),
      )}
      {radio("On delivery", value == OnDelivery, OnDelivery)}
    </div>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={method: Card(Card.empty)},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async payment => {
      await Server.save(payment)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Choice />
      <Form.NestedCard>
        <Card.Field
          field=Number
          render={field =>
            Ui.text(~label="Card number")({
              ...field,
              handleChange: number => field.handleChange(Card.spaced(number)),
            })}
        />
        <Card.Field field=Expiry render={Ui.text(~label="Expiry", ~placeholder="09/28")} />
      </Form.NestedCard>
      <Form.NestedTransfer>
        <Transfer.Field field=Iban render={Ui.text(~label="IBAN")} />
      </Form.NestedTransfer>
      <Ui.Submit label="Pay" />
    </form>
  </Form.Provider>
}
