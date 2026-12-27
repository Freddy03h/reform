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

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty),
    On(Email, Rule.email),
    On(Plan, Rule.nonEmpty),
    On(Seats, Rule.int->Rule.andThen(Rule.ensure(seats => seats > 0, "At least one"))),
  ])
}

type step = You | Plan | Summary

// `validateFields` shows the errors of the current step only
let isDone = (form: Form.api, step) =>
  switch step {
  | You => form.validateFields([Field(Name), Field(Email)])
  | Plan => form.validateFields([Field(Plan), Field(Seats)])
  | Summary => true
  }

module Summary = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let {name, email, plan, seats} = Form.useWatch(form, values => values)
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

  let next = () =>
    if isDone(form, step) {
      switch step {
      | You => setStep(_ => Plan)
      | Plan => setStep(_ => Summary)
      | Summary => form.submit()
      }
    }

  let onSubmit = event => {
    ReactEvent.Form.preventDefault(event)
    next()
  }

  // The values stay in the form: a step can be unmounted without losing anything
  <Form.Provider value=form>
    <form onSubmit noValidate=true>
      {switch step {
      | You =>
        <>
          <Form.Field field=Name render={Ui.text(~label="Name")} />
          <Form.Field field=Email render={Ui.text(~label="Email", ~type_="email")} />
        </>
      | Plan =>
        <>
          <Form.Field
            field=Plan
            render={Ui.select(~label="Plan", ~options=[("basic", "Basic"), ("pro", "Pro")])}
          />
          <Form.Field field=Seats render={Ui.text(~label="Seats")} />
        </>
      | Summary => <Summary />
      }}
      {step == You
        ? React.null
        : <Ui.Button onClick={() => setStep(step => step == Summary ? Plan : You)}>
            {"Back"->React.string}
          </Ui.Button>}
      <Ui.Submit label={step == Summary ? "Subscribe" : "Next"} />
    </form>
  </Form.Provider>
}
