module Form = {
  module Lenses = %lenses(type state = {country: string, city: string})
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

module City = {
  @react.component
  let make = () => {
    let country = Form.useFormExn()->Form.useWatch(({country}) => country)
    <Form.Field field=City render={Ui.select(~label="City", ~options=citiesOf(country))} />
  }
}

@react.component
let make = () => {
  let form = Form.use(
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
        render={field =>
          Ui.select(~label="Country", ~options=[("fr", "France"), ("jp", "Japan")])({
            ...field,
            // Both writes belong to the same event: no effect, no render in between
            handleChange: country => {
              field.handleChange(country)
              form.handleChange(City, "")
            },
          })}
      />
      <City />
      <Ui.Submit />
    </form>
  </Form.Provider>
}
