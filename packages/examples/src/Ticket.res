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
      <TicketForm.Field
        field=Email
        render={({value, error, handleChange}) => <>
          <label>
            {"Email"->React.string}
            <input
              type_="email"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <TicketForm.Field
        field=Seats
        render={({value, error, handleChange}) => <>
          <label>
            {"Seats"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <button type_="submit" disabled={form.formState == Submitting}>
        {(form.formState == Submitting ? "Sending…" : "Reserve")->React.string}
      </button>
    </form>
  </TicketForm.Provider>
}
