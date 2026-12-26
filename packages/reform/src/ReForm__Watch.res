// Subscribes a component to a part of the form: it only renders again when what it reads changes

@val @scope("Object") external is: ('a, 'a) => bool = "is"
external entries: 'a => dict<unknown> = "%identity"

// A `Set`, a `Date` or a `File` looks just like an empty object: only look into arrays, tuples and
// records, and compare anything else by identity
let isPlain: 'a => bool = %raw(`value =>
  typeof value === "object" && value !== null &&
    (Array.isArray(value) || Object.getPrototypeOf(value) === Object.prototype)
`)

let rec isEqual: 'a. ('a, 'a) => bool = (a, b) =>
  is(a, b) ||
  (isPlain(a) &&
  isPlain(b) &&
  Array.isArray(a) == Array.isArray(b) && {
    let (a, b) = (entries(a), entries(b))
    let keys = a->Dict.keysToArray
    keys->Array.length == b->Dict.keysToArray->Array.length &&
      keys->Array.every(key => b->Dict.has(key) && isEqual(a->Dict.get(key), b->Dict.get(key)))
  })

// `read` may build a new tuple on every call: return the old one as long as its content is the same
let use = (~subscribe, read: unit => 'a): 'a => {
  let last: React.ref<option<'a>> = React.useRef(None)
  let getSnapshot = () => {
    let next = read()
    switch last.current {
    | Some(previous) if isEqual(previous, next) => previous
    | Some(_) | None =>
      last.current = Some(next)
      next
    }
  }
  React.useSyncExternalStoreWithServerSnapshot(
    ~subscribe,
    ~getSnapshot,
    ~getServerSnapshot=getSnapshot,
  )
}
