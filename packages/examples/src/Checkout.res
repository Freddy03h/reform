module Address = {
  module Lenses = %lenses(type state = {street: string, city: string})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {street: "", city: ""}
  let parse = rules(_ => [On(Street, Rule.nonEmpty), On(City, Rule.nonEmpty)])

  // Knows nothing about the forms that use it
  module Fields = {
    @react.component
    let make = () => <>
      <Field field=Street render={Ui.text(~label="Street")} />
      <Field field=City render={Ui.text(~label="City")} />
    </>
  }
}

module Form = {
  module Lenses = %lenses(
    type state = {
      shipping: Address.state,
      // None: same as the shipping address
      billing: option<Address.state>,
    }
  )
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Shipping, Address.parse), On(Billing, Rule.optional(Address.parse))])

  module NestedShipping = {
    let make = nestedField(Shipping, Address.nested)
  }
  module NestedBilling = {
    let make = nestedOptionField(Billing, Address.nested)
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={shipping: Address.empty, billing: None},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async order => {
      await Server.save(order)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <fieldset>
        <legend> {"Shipping address"->React.string} </legend>
        <Form.NestedShipping>
          <Address.Fields />
        </Form.NestedShipping>
      </fieldset>
      <Form.Field
        field=Billing
        render={({value, handleChange}) =>
          <label className="checkbox">
            <input
              type_="checkbox"
              checked={value == None}
              onChange={_ => handleChange(value == None ? Some(Address.empty) : None)}
            />
            {"Bill to the same address"->React.string}
          </label>}
      />
      <Form.NestedBilling>
        <fieldset>
          <legend> {"Billing address"->React.string} </legend>
          <Address.Fields />
        </fieldset>
      </Form.NestedBilling>
      <Ui.Submit label="Order" />
    </form>
  </Form.Provider>
}
