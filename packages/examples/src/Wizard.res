// 1. The form: one for all the steps

module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      email: string,
      plan: string,
      seats: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let atLeastOne = Rule.ensure(seats => seats > 0, "At least one")

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty),
    On(Email, Rule.email),
    On(Plan, Rule.nonEmpty),
    On(Seats, Rule.int->Rule.andThen(atLeastOne)),
  ])
}

// 2. The steps

type step = You | Plan | Summary

// Shows the errors of this step only, and tells whether there is none
let isDone = (form: Form.api, step) =>
  switch step {
  | You => form.validateFields([Field(Name), Field(Email)])
  | Plan => form.validateFields([Field(Plan), Field(Seats)])
  | Summary => true
  }

// 3. The components

module You = {
  @react.component
  let make = () => <>
    <Form.Field
      field=Name
      render={({value, error, handleChange}) => <>
        <label>
          {"Name"->React.string}
          <input
            type_="text" value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
          />
        </label>
        <p role="alert"> {error->Option.getOr("")->React.string} </p>
      </>}
    />

    <Form.Field
      field=Email
      render={({value, error, handleChange}) => <>
        <label>
          {"Email"->React.string}
          <input
            type_="email" value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
          />
        </label>
        <p role="alert"> {error->Option.getOr("")->React.string} </p>
      </>}
    />
  </>
}

module Plan = {
  @react.component
  let make = () => <>
    <Form.Field
      field=Plan
      render={({value, error, handleChange}) => <>
        <label>
          {"Plan"->React.string}
          <select value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}>
            <option value=""> {"Choose…"->React.string} </option>
            <option value="basic"> {"Basic"->React.string} </option>
            <option value="pro"> {"Pro"->React.string} </option>
          </select>
        </label>
        <p role="alert"> {error->Option.getOr("")->React.string} </p>
      </>}
    />

    <Form.Field
      field=Seats
      render={({value, error, handleChange}) => <>
        <label>
          {"Seats"->React.string}
          <input
            type_="text" value onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
          />
        </label>
        <p role="alert"> {error->Option.getOr("")->React.string} </p>
      </>}
    />
  </>
}

module Summary = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let {name, email, plan, seats} = form->Form.useWatch(values => values)

    <p> {`${name} (${email}) takes ${seats} seats of the ${plan} plan.`->React.string} </p>
  }
}

@react.component
let make = () => {
  let (step, setStep) = React.useState(() => You)

  let form = Form.use(
    ~initialState={name: "", email: "", plan: "", seats: "1"},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  let onSubmit = event => {
    ReactEvent.Form.preventDefault(event)

    if isDone(form, step) {
      switch step {
      | You => setStep(_ => Plan)
      | Plan => setStep(_ => Summary)
      | Summary => form.submit()
      }
    }
  }

  // The values stay in the form: a step can leave the page without losing anything
  <Form.Provider value=form>
    <form onSubmit noValidate=true>
      {switch step {
      | You => <You />
      | Plan => <Plan />
      | Summary => <Summary />
      }}

      {step == You
        ? React.null
        : <button
            type_="button"
            className="secondary"
            onClick={_ => setStep(step => step == Summary ? Plan : You)}
          >
            {"Back"->React.string}
          </button>}

      <button type_="submit"> {(step == Summary ? "Subscribe" : "Next")->React.string} </button>
    </form>
  </Form.Provider>
}
