// 1. The form: nothing to refuse, and nothing to send

module Form = {
  module Lenses = %lenses(
    type state = {
      query: string,
      inStock: bool,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let empty = {query: "", inStock: false}

  let parse = rules(_ => [])
}

let books = [
  ("Akira", true),
  ("Berserk", false),
  ("Monster", true),
  ("Nana", false),
  ("Pluto", true),
]

// 2. From the address of the page to the values, and back

let read = (): Form.state => {
  let params = Browser.Params.make(Browser.search)

  {
    query: params->Browser.Params.get("query")->Option.getOr(""),
    inStock: params->Browser.Params.get("stock") == Some("1"),
  }
}

let write = ({query, inStock}: Form.state) => {
  let params = dict{}

  if query != "" {
    params->Dict.set("query", query)
  }
  if inStock {
    params->Dict.set("stock", "1")
  }

  let search = params->Browser.Params.fromDict->Browser.Params.toString
  Browser.replaceState(search == "" ? Browser.pathname : `?${search}`)
}

// 3. The components

module Results = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let filters = form.values
    let (isReady, setReady) = React.useState(() => false)

    React.useEffect0(() => {
      form.resetForm(~values=read())
      setReady(_ => true)
      None
    })

    // Not before the address was read: it would be emptied
    React.useEffect2(() => {
      if isReady {
        write(filters)
      }
      None
    }, (filters, isReady))

    let found = books->Array.filter(((title, isInStock)) => {
      let matches = title->String.toLowerCase->String.includes(filters.query->String.toLowerCase)
      matches && (isInStock || !filters.inStock)
    })

    <ul>
      {found->Array.map(((title, _)) => <li key=title> {title->React.string} </li>)->React.array}
    </ul>
  }
}

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState=Form.empty,
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async _ => Ok()),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit role="search">
      <Form.Field
        field=Query
        render={({value, handleChange}) =>
          <label>
            {"Title"->React.string}
            <input
              type_="search"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>}
      />

      <Form.Field
        field=InStock
        render={({value, handleChange}) =>
          <label className="checkbox">
            <input type_="checkbox" checked=value onChange={_ => handleChange(!value)} />
            {"In stock"->React.string}
          </label>}
      />

      <Results />
    </form>
  </Form.Provider>
}
