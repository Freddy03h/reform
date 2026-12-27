// Each case only holds its own fields: a card without a number cannot be sent as a transfer

type method =
  | Card(CardForm.state)
  | Transfer(TransferForm.state)
  | OnDelivery

module Lenses = %lenses(
  type state = {
    method: method,
  }
)

include Lenses
include ReForm.Make(Lenses)

// A rule is a function: this one applies the rules of the chosen case
let methodRule = method =>
  switch method {
  | Card(card) => CardForm.parse(card)->Result.map(card => Card(card))
  | Transfer(transfer) => TransferForm.parse(transfer)->Result.map(transfer => Transfer(transfer))
  | OnDelivery => Ok(OnDelivery)
  }

let parse = rules(_ => [On(Method, methodRule)])

// The components that open the form of a case: how to read it, and how to put it back

module Card = {
  let make = nestedCaseField(
    Method,
    ~get=method =>
      switch method {
      | Card(card) => Some(card)
      | Transfer(_) | OnDelivery => None
      },
    ~set=card => Card(card),
    CardForm.nested,
  )
}

module Transfer = {
  let make = nestedCaseField(
    Method,
    ~get=method =>
      switch method {
      | Transfer(transfer) => Some(transfer)
      | Card(_) | OnDelivery => None
      },
    ~set=transfer => Transfer(transfer),
    TransferForm.nested,
  )
}
