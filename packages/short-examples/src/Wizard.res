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
    <Form.Field field=Name render={Fields.text(~label="Name")} />
    <Form.Field field=Email render={Fields.text(~label="Email", ~type_="email")} />
  </>
}

module Plan = {
  @react.component
  let make = () => <>
    <Form.Field
      field=Plan
      render={Fields.select(~label="Plan", ~options=[("basic", "Basic"), ("pro", "Pro")])}
    />
    <Form.Field field=Seats render={Fields.text(~label="Seats")} />
  </>
}

module Summary = {
  @react.component
  let make = () => {
    let {name, email, plan, seats} = Form.useFormExn().values

    <p> {`${name} (${email}) takes ${seats} seats of the ${plan} plan.`->React.string} </p>
  }
}

@react.component
let make = () => {
  let (step, setStep) = React.useState(() => You)

  let form = Form.useForm(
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
        : <Fields.Button
            label="Back" onClick={() => setStep(step => step == Summary ? Plan : You)}
          />}

      <Fields.Submit label={step == Summary ? "Subscribe" : "Next"} />
    </form>
  </Form.Provider>
}
