type line = {label: string, quantity: int, price: float}
type invoice = {customer: string, lines: array<line>}

module Line = {
  module Lenses = %lenses(type state = {label: string, quantity: string, price: string})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {label: "", quantity: "1", price: ""}

  let parse = parser((_, {check}) =>
    switch (check(Label, Rule.nonEmpty), check(Quantity, Rule.int), check(Price, Rule.float)) {
    | (Some(label), Some(quantity), Some(price)) => Some(({label, quantity, price}: line))
    | _ => None
    }
  )

  // An unfinished line counts for nothing
  let amount = ({quantity, price}) =>
    switch (Rule.int(quantity), Rule.float(price)) {
    | (Ok(quantity), Ok(price)) => quantity->Int.toFloat *. price
    | _ => 0.
    }
}

module Form = {
  module Lenses = %lenses(type state = {customer: string, lines: array<Line.state>})
  include Lenses
  include ReForm.Make(Lenses)

  let someLines = Rule.ensure(lines => lines->Array.length > 0, "Add at least one line")

  let parse = parser((_, {check}) =>
    switch (
      check(Customer, Rule.nonEmpty),
      check(Lines, someLines->Rule.andThen(Rule.array(Line.parse))),
    ) {
    | (Some(customer), Some(lines)) => Some(({customer, lines}: invoice))
    | _ => None
    }
  )

  module NestedLines = {
    let make = nestedArrayField(Lines, Line.nested)
  }
}

// Only renders when the total changes, not on every keystroke
module Total = {
  @react.component
  let make = () => {
    let total =
      Form.useFormExn()->Form.useWatch(({lines}) =>
        lines->Array.reduce(0., (total, line) => total +. Line.amount(line))
      )
    <output> {`Total: ${total->Float.toFixed(~digits=2)}`->React.string} </output>
  }
}

module Lines = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()

    let moveUp = index => {
      let lines = form.getValues().lines->Array.copy
      let moved = lines->Array.getUnsafe(index)
      lines->Array.set(index, lines->Array.getUnsafe(index - 1))
      lines->Array.set(index - 1, moved)
      form.handleChange(Lines, lines)
    }

    <>
      <Form.NestedLines>
        {(~index) =>
          <div className="row">
            <Line.Field field=Label render={Ui.text(~label="Item")} />
            <Line.Field field=Quantity render={Ui.text(~label="Quantity")} />
            <Line.Field field=Price render={Ui.text(~label="Price")} />
            <Ui.Button label="Move up" disabled={index == 0} onClick={() => moveUp(index)}>
              {"↑"->React.string}
            </Ui.Button>
            <Ui.Button label="Remove" onClick={() => form.arrayRemoveByIndex(Lines, index)}>
              {"×"->React.string}
            </Ui.Button>
          </div>}
      </Form.NestedLines>
      <Form.Field
        field=Lines
        render={({error}) =>
          error->Option.mapOr(React.null, error =>
            <p className="field-error" role="alert"> {error->React.string} </p>
          )}
      />
      <Ui.Button onClick={() => form.arrayPush(Lines, Line.empty)}>
        {"Add a line"->React.string}
      </Ui.Button>
    </>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={
      customer: "",
      lines: [{label: "Notebook", quantity: "2", price: "4.50"}, Line.empty],
    },
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async (invoice: invoice) => {
      await Server.save(invoice)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Customer render={Ui.text(~label="Customer")} />
      <Lines />
      <Total />
      <Ui.Submit label="Send the invoice" />
    </form>
  </Form.Provider>
}
