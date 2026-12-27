// What the server wants
type product = {name: string, price: float, stock: option<int>}

module Form = {
  // What the user types
  module Lenses = %lenses(type state = {name: string, price: string, stock: string})
  include Lenses
  include ReForm.Make(Lenses)

  let positive = Rule.ensure(price => price > 0., "Must be more than 0")

  let parse = parser((_, {check}) =>
    switch (
      check(Name, Rule.nonEmpty),
      check(Price, Rule.float->Rule.andThen(positive)),
      check(Stock, Rule.blank(Rule.int)),
    ) {
    | (Some(name), Some(price), Some(stock)) => Some(({name, price, stock}: product))
    | _ => None
    }
  )
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={name: "", price: "", stock: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async (product: product) => {
      await Server.save(product)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Name render={Ui.text(~label="Name")} />
      <Form.Field field=Price render={Ui.text(~label="Price", ~placeholder="19.90")} />
      <Form.Field field=Stock render={Ui.text(~label="Stock (blank when unlimited)")} />
      <Ui.Submit />
    </form>
  </Form.Provider>
}
