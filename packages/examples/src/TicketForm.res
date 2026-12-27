// The form, for the browser and for the server: it has no directive

// What the server expects
type ticket = {email: string, seats: int}

// What the user types
module Lenses = %lenses(
  type state = {
    email: string,
    seats: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let atLeastOne = Rule.ensure(seats => seats > 0, "At least one")

let parse = parser((_, {check}) => {
  let email = check(Email, Rule.email)
  let seats = check(Seats, Rule.int->Rule.andThen(atLeastOne))

  switch (email, seats) {
  | (Some(email), Some(seats)) => Some(({email, seats}: ticket))
  | _ => None
  }
})

// For the browser: the same errors, but the values stay as they were typed
let check = values => parse(values)->Result.map(_ => values)
