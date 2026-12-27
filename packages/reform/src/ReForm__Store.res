// Everything ReForm knows about a form besides its values. There is only one, at the root: nested
// forms read and write it under their own path.
//
// A path looks like "Order.Address.City". In an array it goes through the key of the item, not its
// index ("Lines.+2.Price"), so that an error follows its item when the others move.

module Rule = ReForm__Rule

type formState =
  | Dirty
  | Submitting
  | Pristine
  | Errored
  | SubmitFailed(option<string>)
  | Valid

type t = {
  formState: formState,
  // The values differ from the last saved ones
  isDirty: bool,
  // Every error of the current values, visible or not
  errors: dict<string>,
  // Errors that no rule can find, given by the server or an asynchronous check. They stay until
  // their field changes or the form is sent again.
  given: dict<string>,
  // Where errors are visible. "A.B" only stands for this field, "A.B." for its content, "" for the
  // whole form. The most precise mark wins.
  shown: dict<bool>,
  itemKeys: dict<array<string>>,
  nextKey: int,
}

let empty = {
  formState: Pristine,
  isDirty: false,
  errors: dict{},
  given: dict{},
  shown: dict{},
  itemKeys: dict{},
  nextKey: 0,
}

let join = (path, name) => path == "" ? name : `${path}.${name}`

let contentOf = path => path == "" ? "" : `${path}.`

let isUnder = (key, path) => key->String.startsWith(contentOf(path))

let isAt = (key, path) => key == path || isUnder(key, path)

let filterKeys = (dict, predicate) =>
  dict->Dict.toArray->Array.filter(((key, _)) => predicate(key))->Dict.fromArray

let setKeys = (dict, entries) => dict->Dict.toArray->Array.concat(entries)->Dict.fromArray

// Visibility of the errors

let rec isContentShown = (store, path) =>
  switch store.shown->Dict.get(contentOf(path)) {
  | Some(shown) => shown
  | None if path == "" => false
  | None => isContentShown(store, path->String.slice(~start=0, ~end=path->parentEnd))
  }
and parentEnd = path => Math.Int.max(path->String.lastIndexOf("."), 0)

let isShown = (store, path) =>
  switch store.shown->Dict.get(path) {
  | Some(shown) if path != "" => shown
  | Some(_) | None => isContentShown(store, path->String.slice(~start=0, ~end=path->parentEnd))
  }

let mark = (store, path, shown) => {
  ...store,
  shown: store.shown
  ->filterKeys(key => !isAt(key, path))
  ->setKeys([(path, shown), (contentOf(path), shown)]),
}

let show = (store, path) => store->mark(path, true)

let showOnly = (store, path) => {...store, shown: store.shown->setKeys([(path, true)])}

let hideContent = (store, path) => {
  ...store,
  given: store.given->filterKeys(key => !isUnder(key, path)),
  shown: store.shown
  ->filterKeys(key => !isUnder(key, path))
  ->setKeys([(contentOf(path), false)]),
}

// Shows the whole content of `path`, except `excluded` which keeps its own marks
let showExcept = (store, path, excluded) => {
  let kept = excluded->Array.flatMap(path =>
    [
      (path, store->isShown(path)),
      (contentOf(path), store->isContentShown(path)),
      ...store.shown
      ->Dict.toArray
      ->Array.filter(((key, _)) => key != contentOf(path) && isUnder(key, path)),
    ]
  )
  let store = store->show(path)
  {...store, shown: store.shown->setKeys(kept)}
}

let shownError = (store, path) =>
  store.errors->Dict.get(path)->Option.flatMap(error => store->isShown(path) ? Some(error) : None)

// Keys of the items of an array

let keysOf = (store, path, ~length) =>
  switch store.itemKeys->Dict.get(path) {
  | None => Array.fromInitializer(~length, index => index->Int.toString)
  | Some(keys) =>
    Array.fromInitializer(~length, index =>
      keys->Array.get(index)->Option.getOr(`~${index->Int.toString}`)
    )
  }

let forgetItem = (store, path) => {
  ...store,
  given: store.given->filterKeys(key => !isAt(key, path)),
  shown: store.shown->filterKeys(key => !isAt(key, path)),
  itemKeys: store.itemKeys->filterKeys(key => !isAt(key, path)),
}

let replaceKeys = (store, path, oldKeys, keys) => {
  let store =
    oldKeys
    ->Array.filter(key => !(keys->Array.includes(key)))
    ->Array.reduce(store, (store, key) => store->forgetItem(join(path, key)))
  {...store, itemKeys: store.itemKeys->setKeys([(path, keys)])}
}

// Updates the keys after an array was replaced: an unchanged item keeps its key, so does an item
// changed in place, and a new item gets a fresh one and hides its errors.
let reconcile = (store, path, before: array<'a>, after: array<'a>) => {
  let oldKeys = store->keysOf(path, ~length=before->Array.length)
  let taken = before->Array.map(_ => false)
  let take = index => {
    taken->Array.set(index, true)
    oldKeys->Array.get(index)
  }
  let isFree = index => taken->Array.get(index) == Some(false)
  let sameItem = (a: option<'a>, b: 'a) =>
    switch a {
    | Some(a) => a === b
    | None => false
    }

  let inPlace =
    after->Array.mapWithIndex((item, index) =>
      before->Array.get(index)->sameItem(item) ? take(index) : None
    )
  let moved = after->Array.mapWithIndex((item, index) =>
    switch inPlace->Array.getUnsafe(index) {
    | Some(key) => Some(key)
    | None =>
      switch before->Array.findIndexWithIndex((other, i) => isFree(i) && other === item) {
      | -1 => None
      | found => take(found)
      }
    }
  )
  let sameLength = before->Array.length == after->Array.length
  let nextKey = ref(store.nextKey)
  let added = []
  let keys = moved->Array.mapWithIndex((key, index) =>
    switch key {
    | Some(key) => key
    | None =>
      switch sameLength && isFree(index) ? take(index) : None {
      | Some(key) => key
      | None =>
        nextKey := nextKey.contents + 1
        let key = `+${nextKey.contents->Int.toString}`
        added->Array.push(key)
        key
      }
    }
  )

  added->Array.reduce({...store, nextKey: nextKey.contents}->replaceKeys(path, oldKeys, keys), (
    store,
    key,
  ) => store->mark(join(path, key), false))
}

// Exact removal: `reconcile` cannot tell two identical items apart
let keepItems = (store, path, ~length, isKept) => {
  let keys = store->keysOf(path, ~length)
  store->replaceKeys(path, keys, keys->Array.filterWithIndex((_, index) => isKept(index)))
}

// Rules give paths by index, the store keeps them by key
let resolve = (store, base, path: array<Rule.segment>) =>
  path->Array.reduce(base, (current, segment) =>
    switch segment {
    | Name(name) => join(current, name)
    | Index(index) =>
      let key =
        store
        ->keysOf(current, ~length=index + 1)
        ->Array.get(index)
        ->Option.getOr(index->Int.toString)
      join(current, key)
    }
  )

// The first error of a field wins
let withIssues = (store, issues: array<Rule.issue>) => {
  let errors = dict{}
  issues->Array.forEach(({path, message}) => {
    let path = store->resolve("", path)
    if errors->Dict.get(path) == None {
      errors->Dict.set(path, message)
    }
  })
  store.given->Dict.forEachWithKey((message, path) =>
    if errors->Dict.get(path) == None {
      errors->Dict.set(path, message)
    }
  )
  {...store, errors}
}

// Errors on a field are kept, the one of the whole form is returned: it has no field to be shown on
let give = (store, base, issues: array<Rule.issue>) =>
  issues->Array.reduce((store, None), ((store, whole), {path, message}) =>
    switch store->resolve(base, path) {
    | "" => (store, whole->Option.isSome ? whole : Some(message))
    | path => ({...store, given: store.given->setKeys([(path, message)])}->showOnly(path), whole)
    }
  )

// A changed value drops what was given on it and on what contains it
let dropGiven = (store, path) => {
  ...store,
  given: store.given->filterKeys(key => !isAt(path, key)),
}

let hasErrors = (store, path, ~except=[]) =>
  store.errors
  ->Dict.keysToArray
  ->Array.some(key => isAt(key, path) && !(except->Array.some(excluded => isAt(key, excluded))))

// The outcome of a submit stays until the next change, `Errored` until nothing is wrong anymore
let settle = (store, ~isDirty, ~isChanged) => {
  ...store,
  isDirty,
  formState: switch store.formState {
  | Submitting => Submitting
  | Errored if !(store.errors->Dict.isEmpty) => Errored
  | (SubmitFailed(_) | Valid) as outcome if !isChanged => outcome
  | Errored | SubmitFailed(_) | Valid | Dirty | Pristine => isDirty ? Dirty : Pristine
  },
}
