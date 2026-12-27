// The idea of rescript-react-update: a reducer returns the next state together with the side effect
// to run, and the side effect answers with actions.
//
// The state lives outside of React, for two reasons: a change only renders the components that read
// it, and a value can be read back right after it was sent.

type update<'state, 'action> =
  | NoUpdate
  | Update('state)
  | UpdateWithSideEffects('state, ('action => unit) => unit)

type t<'state, 'action> = {
  getState: unit => 'state,
  send: 'action => unit,
  subscribe: (unit => unit) => unit => unit,
}

let make = (reducer: ('state, 'action) => update<'state, 'action>, initialState) => {
  let state = ref(initialState)
  let listeners = Set.make()

  let commit = next => {
    state := next
    listeners->Set.forEach(listener => listener())
  }

  let rec send = action =>
    switch reducer(state.contents, action) {
    | NoUpdate => ()
    | Update(next) => commit(next)
    | UpdateWithSideEffects(next, sideEffect) =>
      commit(next)
      sideEffect(send)
    }

  {
    getState: () => state.contents,
    send,
    subscribe: listener => {
      listeners->Set.add(listener)
      () => listeners->Set.delete(listener)->ignore
    },
  }
}
