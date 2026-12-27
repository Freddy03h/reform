// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      country: string,
      city: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Country, Rule.nonEmpty), On(City, Rule.nonEmpty)])
}

let citiesOf = country =>
  switch country {
  | "fr" => [("paris", "Paris"), ("lyon", "Lyon")]
  | "jp" => [("tokyo", "Tokyo"), ("osaka", "Osaka")]
  | _ => []
  }

// 2. The components

module City = {
  @react.component
  let make = () => {
    let {country} = Form.useFormExn().values

    <Form.Field field=City render={Fields.select(~label="City", ~options=citiesOf(country))} />
  }
}

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={country: "", city: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Country
        render={field => {
          // Both writes belong to the same event: no effect, no render in between
          let handleChange = country => {
            field.handleChange(country)
            form.handleChange(City, "")
          }

          Fields.select(~label="Country", ~options=[("fr", "France"), ("jp", "Japan")])({
            ...field,
            handleChange,
          })
        }}
      />

      <City />

      <Fields.Submit label="Save" />
    </form>
  </Form.Provider>
}
