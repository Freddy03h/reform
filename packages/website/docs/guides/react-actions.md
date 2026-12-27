---
title: With React actions
description: "Server Functions, optimistic lists, and why ReForm keeps onSubmit."
---

React has tools of its own around forms: [`<form action>`](https://react.dev/reference/react-dom/components/form),
[Server Functions](https://react.dev/reference/rsc/server-functions),
[`useOptimistic`](https://react.dev/reference/react/useOptimistic). None is needed to use ReForm. This
page tells which ones go well with it.

## Keep `onSubmit`

With `<form action={fn}>`, the values live in the page. React reads the inputs when the form is sent, and
gives their text to the function. With ReForm the values live in a typed state, which is also why the
same form works in [React Native](../use-cases/native.mdx), where there is no `<form>`.

ReForm already has what comes with an action:

| React | ReForm |
| --- | --- |
| `<form action>` | `onSubmit`, which receives [converted values](./rules.md) |
| `useFormStatus` | `ReForm.useStatus`, in any component of the form |
| the errors returned to `useActionState` | [`send(Refused(…))`](./sending.md), each one on its field |
| the inputs emptied after an action | `form.resetForm`, when you decide |

Do not give `form.submit` to `action`. React then resets the inputs of the page, so a `<select>` or a
checkbox looks empty during the submit, while the form still has its value.

## Send to a Server Function

A Server Function is called like any function that returns a promise, so `Form.promise` takes it. The
server must not trust the browser: it runs the same `parse` again. That takes three files. `@@directive`
writes `'use server'` or `'use client'` at the top of the JavaScript file.

**The form** belongs to both sides, so it has no directive:

```rescript title="BookingForm.res"
type booking = {email: string, seats: int}

module Lenses = %lenses(type state = {email: string, seats: string})
include Lenses
include ReForm.Make(Lenses)

let parse = parser((_, {check}) => {
  let email = check(Email, Rule.email)
  let seats = check(Seats, Rule.int)

  switch (email, seats) {
  | (Some(email), Some(seats)) => Some(({email, seats}: booking))
  | _ => None
  }
})

// For the browser: the same errors, but the values stay as they were typed
let check = values => parse(values)->Result.map(_ => values)
```

**The function** runs on the server. It answers as `Form.promise` expects:

```rescript title="Actions.res"
@@directive("'use server'")

let book = async values =>
  switch BookingForm.parse(values) {
  | Error(issues) => Error(issues)
  | Ok({seats}) if seats > 10 => Error([BookingForm.issue(Seats, "Only 10 left")])
  | Ok(booking) =>
    await Api.save(booking)
    Ok()
  }
```

**The component** runs in the browser:

```rescript title="Booking.res"
@@directive("'use client'")

@react.component
let make = () => {
  let form = BookingForm.useForm(
    ~initialState={email: "", seats: "1"},
    ~parse=BookingForm.check,
    ~onSubmit=BookingForm.promise(Actions.book),
  )

  <BookingForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      // …
      <button type_="submit"> {"Book"->React.string} </button>
    </form>
  </BookingForm.Provider>
}
```

Only `parse` and `issue` work on the server. Without `'use client'` in this file, React fails with an
error such as `useRef is not a function`.

"Only 10 left" appears on the `Seats` field, as any [error of the server](./sending.md). See it at work
in [Check again on the server](../use-cases/ticket.mdx).

When the values are sent as they were typed, with `rules`, there is nothing to convert: `parse` is enough
for both sides.

A server without Server Components, such as an API in Node, can run `parse` in the same way.

## Show the result before the answer

`useOptimistic` shows a value while it is being sent, and drops it if the server refuses. It works inside
a transition, so start one in `onSubmit`:

```rescript
module Note = {
  module Lenses = %lenses(type state = {text: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Text, Rule.nonEmpty)])
}

let useNotes = () => {
  let (notes, setNotes) = React.useState(() => [])
  let (shown, show) = React.useOptimistic(notes, ~updateFn=(notes, text) =>
    notes->Array.concat([text])
  )

  let form = Note.useForm(~initialState={text: ""}, ~parse=Note.parse, ~onSubmit=({
    output: {text},
    form,
    send,
  }) => {
    React.startTransitionAsync(async () => {
      show(text)

      switch await Api.save(text) {
      | () =>
        // After `await`, React needs a transition again
        React.startTransition(() => setNotes(notes => notes->Array.concat([text])))
        send(Saved)
        form.resetForm(~values={text: ""})
      | exception _ => send(Failed("Not saved, try again"))
      }
    })
    None
  })

  (form, shown)
}
```

`useOptimistic` comes from `react`, not from `react-dom`, so it does not need a browser.

## Without JavaScript

A form with a Server Function in `action` can be sent before the JavaScript of the page is loaded. A form
of ReForm cannot: its values are in a React state. When this matters, for a contact form on a public page
for example, use `<form action>` alone, and check what it receives on the server.
