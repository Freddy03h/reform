// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      username: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let shape = Rule.ensure(
    name => /^[a-z0-9]{3,}$/i->RegExp.test(name),
    "3 letters or digits, or more",
  )

  let parse = rules(_ => [On(Username, shape)])

  // Only the server knows
  let taken = issue(Username, "Already taken")
}

// 2. The components

// Asks the server once the user stops typing
module Availability = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let username = form->Form.useWatch(({username}) => username)

    React.useEffect1(() => {
      let isCurrent = ref(true)

      let timer = setTimeout(() =>
        Server.isTaken(username)
        ->Promise.thenResolve(
          isTaken =>
            if isTaken && isCurrent.contents {
              form.addErrors([Form.taken])
            },
        )
        ->ignore
      , 300)

      // The name changed: forget the previous question
      Some(
        () => {
          isCurrent := false
          clearTimeout(timer)
        },
      )
    }, [username])

    React.null
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={username: ""},
    ~parse=Form.parse,
    // The server has the last word: someone may have been faster
    ~onSubmit=Form.promise(async ({username}: Form.state) =>
      if await Server.isTaken(username) {
        Error([Form.taken])
      } else {
        await Server.save({"username": username})
        Ok()
      }
    ),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Username
        render={({value, error, handleChange}) => <>
          <label>
            {"Username"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              placeholder="ada"
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Availability />

      <button type_="submit"> {"Reserve"->React.string} </button>
    </form>
  </Form.Provider>
}
