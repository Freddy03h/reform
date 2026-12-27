// The Server Functions

@@directive("'use server'")

// Anyone can call it, with anything: it checks again, with the rules of the form
let reserve = async (values: TicketForm.state) =>
  switch TicketForm.parse(values) {
  | Error(issues) => Error(issues)

  | Ok(ticket) =>
    // What only the server knows
    let left = await Server.seatsLeft()

    if ticket.seats > left {
      Error([TicketForm.issue(Seats, `Only ${left->Int.toString} left`)])
    } else {
      await Server.save(ticket)
      Ok()
    }
  }
