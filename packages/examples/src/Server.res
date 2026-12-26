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
