// Stands for your server. It answers after a while, and the page shows what it received.
let delay = ref(700)
let received: ref<option<unknown> => unit> = ref(_ => ())

external toUnknown: 'a => unknown = "%identity"

let wait = () => Promise.make((resolve, _) => setTimeout(() => resolve(), delay.contents)->ignore)

let save = async values => {
  await wait()
  received.contents(Some(toUnknown(values)))
}

let isTaken = async name => {
  await wait()
  ["ada", "admin", "grace"]->Array.includes(name->String.toLowerCase)
}

let seatsLeft = async () => {
  await wait()
  4
}

type answer = Received | UnknownDomain | Spam

let contact = async (email, message) => {
  await save({"email": email, "message": message})

  if message->String.includes("http") {
    Spam
  } else if email->String.endsWith("@example.org") {
    UnknownDomain
  } else {
    Received
  }
}

// Calls back when it is done, and returns a function that cancels the request. It is slower, to
// leave the time to cancel.
let post = (values, ~onDone) => {
  let timer = setTimeout(() => {
    received.contents(Some(toUnknown(values)))
    onDone()
  }, delay.contents * 4)

  () => {
    clearTimeout(timer)
    received.contents(Some(toUnknown("Cancelled before the answer")))
  }
}
