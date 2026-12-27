---
title: How it works
description: "A form is a reducer, and sending it is a side effect."
---

You can write forms without reading this page. It helps to understand why `onSubmit` looks the way it
does, and what happens when.

ReForm is built on [ReScript React Update](https://github.com/bloodyowl/rescript-react-update), a
small library that adds one idea to the reducers of React.

## A reducer that also says what to do

With `useReducer`, everything that happens is an **action**, and one function computes the next state
from it. That function must only compute. So a request to a server has to live somewhere else, often
in an effect that watches the state to guess what to do.

With ReScript React Update, the reducer answers with the next state **and** the work to start, called a
**side effect**. Here is one that loads a quote. The state and the actions are
[variants](../reading-the-examples.md#one-of-several-cases), and `Loaded` carries the text:

```rescript
type state = Idle | Loading | Loaded(string)
type action = Load | Receive(string)

let reducer = (_state, action): ReactUpdate.update<action, state> =>
  switch action {
  | Load =>
    UpdateWithSideEffects(
      // The next state
      Loading,
      // The work to start once it is on screen
      ({send}) => {
        let request = Api.get("/quote", ~onDone=text => send(Receive(text)))

        // How to cancel it
        Some(() => request->Api.cancel)
      },
    )

  | Receive(text) => Update(Loaded(text))
  }
```

Three things to notice:

- The reducer does not run the work, it returns it. The library starts it after the render.
- The work never touches the state. When it has something to say, it `send`s another action.
- It may return a function that cancels it, as `useEffect` returns its cleanup, or `None`. This function goes
  in a [`Some`](../reading-the-examples.md#a-value-that-may-be-missing).

Reading the reducer is then enough to know everything that can happen, in which order.

## In a form

ReForm writes this reducer for you. You only write the side effect: this is `onSubmit`.

| What happens | Next state | Side effect |
| --- | --- | --- |
| the user types | the new values, and their errors | |
| the user submits, and a rule refuses | `Errored` | `onSubmitFail` |
| the user submits, and every rule accepts | `Submitting` | **`onSubmit`** |
| `send(Saved)` | `Valid`, or `Dirty` if something was typed meanwhile | |
| `send(Refused(…))` | `Errored`, with the errors on their fields | |
| `send(Failed(…))` | `SubmitFailed` | |
| `resetForm()` | the saved values, `Pristine` | cancels the pending `onSubmit` |
| the form leaves the page | | cancels the pending `onSubmit` |

This is why `onSubmit` ends with `send` instead of returning a result: the answer is one more action.
The form knows that it is waiting, ignores a double click, and ignores an answer that comes after a
reset.

If you would rather write `async` and `await`, `Form.promise` turns such a function into a side effect.
[Sending the form](./sending.md) shows both.

## What it asks from you

- **`parse` only computes.** React runs reducers while rendering, so it runs `parse` there too. See
  [A rule only computes](./rules.md#a-rule-only-computes).
- **The work goes in `onSubmit`**, or in an event handler or an effect of your own.
