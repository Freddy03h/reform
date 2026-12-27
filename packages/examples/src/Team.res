// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      emails: array<string>,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  // The rules receive the values: an item can be compared with the others
  let parse = rules(({emails}) => {
    let unique = Rule.ensure(
      email => emails->Array.filter(other => other == email)->Array.length == 1,
      "Already in the team",
    )

    [On(Emails, Rule.array(Rule.email->Rule.andThen(unique)))]
  })
}

// 2. The components

module Emails = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()

    // Keys that follow the items when one is removed
    let keys = Form.useItemKeys(Emails)

    keys
    ->Array.mapWithIndex((key, index) =>
      <div className="row" key>
        // `EmailsAtExn(index)` is the field of one item
        <Form.Field
          field={EmailsAtExn(index)}
          render={({value, error, handleChange}) =>
            <div>
              <label>
                {"Email"->React.string}
                <input
                  type_="email"
                  value
                  onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
                />
              </label>
              <p role="alert"> {error->Option.getOr("")->React.string} </p>
            </div>}
        />

        <button
          type_="button"
          className="secondary"
          ariaLabel="Remove"
          onClick={_ => form.arrayRemoveByIndex(Emails, index)}
        >
          {"×"->React.string}
        </button>
      </div>
    )
    ->React.array
  }
}

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={emails: ["ada@example.com", ""]},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Emails />

      <button type_="button" className="secondary" onClick={_ => form.arrayPush(Emails, "")}>
        {"Add someone"->React.string}
      </button>

      <button type_="submit"> {"Invite"->React.string} </button>
    </form>
  </Form.Provider>
}
