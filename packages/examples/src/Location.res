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
    let form = Form.useFormExn()

    // Renders again when the country changes
    let country = form->Form.useWatch(({country}) => country)

    <Form.Field
      field=City
      render={({value, error, handleChange}) => <>
        <label>
          {"City"->React.string}
          <select value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}>
            <option value=""> {"Choose…"->React.string} </option>
            {citiesOf(country)
            ->Array.map(((value, label)) =>
              <option key=value value> {label->React.string} </option>
            )
            ->React.array}
          </select>
        </label>
        <p role="alert"> {error->Option.getOr("")->React.string} </p>
      </>}
    />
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
        render={({value, error, handleChange}) => <>
          <label>
            {"Country"->React.string}
            <select
              value
              onChange={event => {
                // Both writes belong to the same event: no effect, no render in between
                ReForm.Helpers.handleChange(handleChange, event)
                form.handleChange(City, "")
              }}
            >
              <option value=""> {"Choose…"->React.string} </option>
              <option value="fr"> {"France"->React.string} </option>
              <option value="jp"> {"Japan"->React.string} </option>
            </select>
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <City />

      <button type_="submit"> {"Save"->React.string} </button>
    </form>
  </Form.Provider>
}
