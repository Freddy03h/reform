---
title: Sending the form
description: "Submit, wait for the server, show what it refused, and what to do next."
---

`onSubmit` receives what `parse` built, and returns a promise. The form is `Submitting` until it
answers, and ignores further submits: a double click sends once.

## When the server refuses

The answer uses the same errors as the rules.

```rescript
module Form = {
  module Lenses = %lenses(type state = {email: string, message: string})
  include Lenses
  include ReForm.Make(Lenses)
}

type response = Created | EmailTaken | Overloaded

let answer = response =>
  switch response {
  | Created => Ok()
  // On a field
  | EmailTaken => Error([Form.issue(Email, "Already used")])
  // On the whole form
  | Overloaded => ReForm.Rule.error("Try again in a minute")
  }
```

The error of a field is shown with it, and goes away when the field changes. It never prevents from
sending again: only the server can tell whether it still holds.

If the promise is rejected, the form becomes `SubmitFailed(None)` and the exception goes to the
console.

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

## Once it is saved

`onSuccess` receives the form and what `Ok` holds:

```rescript nocheck
// Empty the form
~onSuccess=(form, _) => form.resetForm(~values=empty)

// Go on with what the server returned
~onSuccess=(form, saved) => form.resetForm(~values=saved)

// Leave
~onSuccess=(_, ()) => closeDialog()
```

Without `~values`, `resetForm()` goes back to the last saved values.

`onSubmitFail` receives the form when a rule refuses the input, for instance to focus the first
error.

## Outside of a submit

`form.addErrors([Form.issue(Username, "Already taken")])` shows an error found by a check that you
run yourself. See [Check a username](../use-cases/username.mdx).
