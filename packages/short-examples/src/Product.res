// 1. What the server expects

type product = {
  name: string,
  price: float,
  stock: option<int>,
}

// 2. The form: what the user types, and how it becomes a product

module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      price: string,
      stock: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let positive = Rule.ensure(price => price > 0., "Must be more than 0")

  // `check` gives the converted value, or `None` after noting the error
  let parse = parser((_, {check}) => {
    let name = check(Name, Rule.nonEmpty)
    let price = check(Price, Rule.float->Rule.andThen(positive))
    let stock = check(Stock, Rule.blank(Rule.int))

    switch (name, price, stock) {
    | (Some(name), Some(price), Some(stock)) => Some(({name, price, stock}: product))
    | _ => None
    }
  })
}

// 3. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={name: "", price: "", stock: ""},
    ~parse=Form.parse,
    // Receives a product, not strings
    ~onSubmit=Form.promise(async (product: product) => {
      await Server.save(product)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Name render={Fields.text(~label="Name")} />
      <Form.Field field=Price render={Fields.text(~label="Price", ~placeholder="19.90")} />
      <Form.Field field=Stock render={Fields.text(~label="Stock (blank when unlimited)")} />

      <Fields.Submit label="Save" />
    </form>
  </Form.Provider>
}
