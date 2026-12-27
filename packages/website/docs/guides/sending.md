---
title: Sending the form
description: "Submit, wait for the server, show what it refused, and what to do next."
---

There are two ways to write `onSubmit`:

- [With a promise](#with-a-promise), when you only have to save and to show what was refused.
- As a side effect, described first, when you also want to cancel the work or to go on with the form.

## As a side effect

`onSubmit` is a side effect, in the sense of
[ReScript React Update](https://github.com/bloodyowl/rescript-react-update): a function that starts
some work, answers later by sending something, and may return a function that cancels the work.
[How it works](./how-it-works.md) explains this idea if you do not know it.

It only runs when `parse` accepts the values, and receives:

| | |
| --- | --- |
| `output` | what `parse` built |
| `send` | ends the submit |
| `form` | the form, to go on with it |

```rescript
module Form = {
  module Lenses = %lenses(type state = {email: string, message: string})
  include Lenses
  include ReForm.Make(Lenses)
}

let onSubmit = ({output, form, send}: Form.submission<Form.state>) => {
  // Starts the work
  let request = Api.post("/messages", output, ~onDone=response =>
    switch response {
    | Created =>
      send(Saved)
      form.resetForm(~values={email: "", message: ""})

    // An error on a field
    | EmailTaken => send(Refused([Form.issue(Email, "Already used")]))

    // An error on the whole form
    | Overloaded => send(Failed("Try again in a minute"))
    }
  )

  // Cancels it
  Some(() => request->Api.cancel)
}
```

`Api` is your own code, here a request that calls `onDone` with one of three answers.

The form is `Submitting` until `send`, and ignores further submits: a double click sends once.

Written directly inside `Form.useForm(~onSubmit=…)`, the function needs no annotation.

## How it ends

| | |
| --- | --- |
| `send(Saved)` | the values become the saved ones, and the form is `Valid` |
| `send(Refused([Form.issue(field, "…")]))` | shows errors on their fields |
| `send(Failed("…"))` | an error on the whole form, found in its [status](#status) |
| `send(Refused([]))` | failed, without a message: the form is `SubmitFailed(None)` |

Use the last one when your application already told the user, with a toast or an alert, or when the
user gave up while sending, by closing a payment sheet for instance. The input is kept, and the form
can be sent again.

What comes next is written right after `send`: empty the form with `form.resetForm(~values)`, close a
dialog, go to another page. Without `~values`, `resetForm()` goes back to the last saved values.

The error of a field goes away when the field changes. It never prevents from sending again: only the
server can tell whether it still holds.

## Cancelling

ReForm calls the function you returned when the form is reset, or leaves the page before the answer.
Return `None` when there is nothing to cancel. Either way, an answer that comes too late is ignored.

See it at work in [Cancel a submit](../use-cases/dialog.mdx).

## With a promise

Most forms only save, with a function that returns a promise. `Form.promise` writes the side effect
for them:

```rescript nocheck
~onSubmit=Form.promise(async (values: Form.state) => {
  switch await Api.save(values) {
  | Created => Ok()
  | EmailTaken => Error([Form.issue(Email, "Already used")])
  }
})
```

`Ok()` sends `Saved`, `Error` sends `Refused`, so `Error([])` fails without a message. A rejected promise makes the form
`SubmitFailed(None)`, and the exception goes to the console.

The type of the values, `(values: Form.state)`, is only needed when you read their fields. Without it, the compiler does not
know the record yet.

As soon as something has to be cancelled, or done with the form afterwards, write the side effect
itself.

## Status

`ReForm.useStatus()` works in any component inside the `Provider`, whatever the form. One submit
button is enough for all your forms.

```rescript
module Submit = {
  @react.component
  let make = () => {
    let {formState} = ReForm.useStatus()

    <button type_="submit" disabled={formState == Submitting}> {"Save"->React.string} </button>
  }
}
```

| `formState` | Meaning |
| --- | --- |
| `Pristine` | same values as the last saved ones |
| `Dirty` | something changed |
| `Errored` | the last submit was refused because of some fields, and errors remain |
| `Submitting` | waiting for the server |
| `Valid` | saved |
| `SubmitFailed(message)` | refused as a whole |

`isDirty` tells whether the values differ from the last saved ones. Typing the original value again
makes it `false`. [Edit a profile](../use-cases/profile.mdx) uses it to warn before leaving the
page.

## When a rule refuses

`onSubmit` does not run. `~onSubmitFail` receives the form instead, for instance to
[focus the first error](../use-cases/accessible.mdx).

`errors` only holds the errors that belong to a field. The one of a rule on
[the whole form](./errors.md#an-error-on-the-whole-form) is in `formState`. To tell the user about
any of them, read both:

```rescript nocheck
~onSubmitFail=({errors, formState}) =>
  switch (formState, errors[0]) {
  | (SubmitFailed(Some(message)), _) | (_, Some({message})) => alert(message)
  | _ => ()
  }
```

## Asking before sending

To ask "Delete this account?", ask before the submit rather than in `onSubmit`: while the question is
open, nothing is being sent.

```rescript nocheck
let askThenSubmit = () =>
  if form.validateExcept([]) {
    confirm(~onConfirm=form.submit)
  } else {
    form.submit()
  }
```

`confirm` is your own dialog. `validateExcept([])` checks every field, since it excludes none. When
something is wrong there is nothing to ask: `submit` shows the errors and calls `~onSubmitFail`, as
usual.

## Outside of a submit

`form.addErrors([Form.issue(Username, "Already taken")])` shows an error found by a check that you
run yourself. See [Check a username](../use-cases/username.mdx).
