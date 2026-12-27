module Form = {
  module Lenses = %lenses(type state = {username: string})
  include Lenses
  include ReForm.Make(Lenses)

  let shape = Rule.ensure(
    name => /^[a-z0-9]{3,}$/i->RegExp.test(name),
    "3 letters or digits, or more",
  )
  let parse = rules(_ => [On(Username, shape)])
  let taken = issue(Username, "Already taken")
}

// Asks the server once the user stops typing
module Availability = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let username = Form.useWatch(form, ({username}) => username)

    React.useEffect1(() => {
      let isCurrent = ref(true)
      let check = async () => {
        let isTaken = await Server.isTaken(username)
        if isTaken && isCurrent.contents {
          form.addErrors([Form.taken])
        }
      }
      let timer = setTimeout(() => check()->ignore, 300)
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
        Ok(await Server.save({"username": username}))
      }
    ),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Username render={Ui.text(~label="Username", ~placeholder="ada")} />
      <Availability />
      <Ui.Submit label="Reserve" />
    </form>
  </Form.Provider>
}
