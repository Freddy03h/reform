// Everything ReForm knows about a form besides its values. There is only one, at the root: nested
// forms read and write it under their own path.
//
// A path looks like "Order.Address.City". In a list it goes through the key of the item, not its
// index ("Lines.+2.Price"), so that an error follows its item when the others move.

type formState =
  | Dirty
  | Submitting
  | Pristine
  | Errored
  | SubmitFailed(option<string>)
  | Valid

type leaf =
  | Passed
  | Failed(string)

type t = {
  formState: formState,
  // Some changes are not saved yet
  isDirty: bool,
  leaves: dict<leaf>,
  itemKeys: dict<array<string>>,
  nextKey: int,
}

let empty = {formState: Pristine, isDirty: false, leaves: dict{}, itemKeys: dict{}, nextKey: 0}

let join = (path, name) => path == "" ? name : `${path}.${name}`

let isUnder = (key, path) => path == "" || key->String.startsWith(`${path}.`)

let filterKeys = (dict, predicate) =>
  dict->Dict.toArray->Array.filter(((key, _)) => predicate(key))->Dict.fromArray

let setKey = (dict, key, value) => {
  let copy = dict->Dict.copy
  copy->Dict.set(key, value)
  copy
}

// Forgets everything under `path`, without touching `path` itself
let dropUnder = (store, path) => {
  ...store,
  leaves: store.leaves->filterKeys(key => !isUnder(key, path)),
  itemKeys: store.itemKeys->filterKeys(key => !isUnder(key, path)),
}

// Forgets the errors of `path` and of its content, but keeps the list keys
let forgetErrors = (store, path) => {
  ...store,
  leaves: store.leaves->filterKeys(key => key != path && !isUnder(key, path)),
}

let isFailed = (store, path) =>
  switch store.leaves->Dict.get(path) {
  | Some(Failed(_)) => true
  | Some(Passed) | None => false
  }

// Keys of the items of a list

let keysOf = (store, path, ~length) =>
  switch store.itemKeys->Dict.get(path) {
  | None => Array.fromInitializer(~length, index => index->Int.toString)
  | Some(keys) =>
    Array.fromInitializer(~length, index =>
      keys->Array.get(index)->Option.getOr(`~${index->Int.toString}`)
    )
  }

let replaceKeys = (store, path, oldKeys, keys) =>
  oldKeys
  ->Array.filter(key => !(keys->Array.includes(key)))
  ->Array.reduce({...store, itemKeys: store.itemKeys->setKey(path, keys)}, (store, key) =>
    store->dropUnder(join(path, key))
  )

// Updates the keys after a list was replaced: an unchanged item keeps its key, so does an item
// changed in place, and a new item gets a fresh one.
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
  let keys = moved->Array.mapWithIndex((key, index) =>
    switch key {
    | Some(key) => key
    | None =>
      switch sameLength && isFree(index) ? take(index) : None {
      | Some(key) => key
      | None =>
        nextKey := nextKey.contents + 1
        `+${nextKey.contents->Int.toString}`
      }
    }
  )

  {...store, nextKey: nextKey.contents}->replaceKeys(path, oldKeys, keys)
}

// Exact removal: `reconcile` cannot tell two identical items apart
let keepItems = (store, path, ~length, isKept) => {
  let keys = store->keysOf(path, ~length)
  store->replaceKeys(path, keys, keys->Array.filterWithIndex((_, index) => isKept(index)))
}

// Conversion between the paths of the schema, by index, and those of the store, by key

let resolve = (store, base, path: ReSchema.path) =>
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

// `key` is under `base`. A field name starts with a capital letter, an item key never does.
let toSchemaPath = (store, base, key): ReSchema.path => {
  let (path, _) =
    key
    ->String.slice(~start=base->String.length + 1)
    ->String.split(".")
    ->Array.reduce((([]: ReSchema.path), base), ((path, current), part) => {
      let keys = store.itemKeys->Dict.get(current)->Option.getOr([])
      let segment: ReSchema.segment = switch (
        /^[A-Z]/->RegExp.test(part),
        keys->Array.indexOf(part),
      ) {
      | (true, _) => Name(part)
      | (false, -1) => Index(part->String.replaceRegExp(/^~/, "")->Int.fromString->Option.getOr(-1))
      | (false, index) => Index(index)
      }
      (path->Array.concat([segment]), join(current, part))
    })
  path
}

let record = (store, base, states: array<ReSchema.pathState>) => {
  let leaves = store.leaves->Dict.copy
  states->Array.forEach(({path, error}) =>
    leaves->Dict.set(
      store->resolve(base, path),
      switch error {
      | Some(error) => Failed(error)
      | None => Passed
      },
    )
  )
  {...store, leaves}
}

// Errors found under `path`, with their path by key
let errorsUnder = (store, path) =>
  store.leaves
  ->Dict.toArray
  ->Array.filterMap(((key, leaf)) =>
    switch leaf {
    | Failed(error) if isUnder(key, path) => Some((key, error))
    | Failed(_) | Passed => None
    }
  )

let markChanged = store => {
  ...store,
  isDirty: true,
  formState: switch store.formState {
  | (Errored | Submitting) as formState => formState
  | Dirty | Pristine | SubmitFailed(_) | Valid => Dirty
  },
}
