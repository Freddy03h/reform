// The component. A hook only runs in the browser, so the file says it.

@@directive("'use client'")

@react.component
let make = () => {
  let form = TicketForm.useForm(
    ~initialState={email: "", seats: "2"},
    ~parse=TicketForm.check,
    ~onSubmit=TicketForm.promise(TicketActions.reserve),
  )

  <TicketForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <TicketForm.Field field=Email render={Fields.text(~label="Email", ~type_="email")} />
      <TicketForm.Field field=Seats render={Fields.text(~label="Seats")} />

      <Fields.Submit label="Reserve" />
    </form>
  </TicketForm.Provider>
}
