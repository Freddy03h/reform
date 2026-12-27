module Form = {
  module Lenses = %lenses(type state = {query: string, inStock: bool})
  include Lenses
  include ReForm.Make(Lenses)

  let empty = {query: "", inStock: false}
}

let books = [
  ("Akira", true),
  ("Berserk", false),
  ("Monster", true),
  ("Nana", false),
  ("Pluto", true),
]

let read = () => {
  let params = Browser.Params.make(Browser.search)
  let query = params->Browser.Params.get("query")->Option.getOr("")
  ({query, inStock: params->Browser.Params.get("stock") == Some("1")}: Form.state)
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

// Nothing is ever sent: the results follow the values
module Results = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let filters = Form.useWatch(form, values => values)

    React.useEffect0(() => {
      form.resetForm(~values=read())
      None
    })
    React.useEffect1(() => {
      if form.getStatus().isDirty {
        write(filters)
      }
      None
    }, [filters])

    let found =
      books->Array.filter(((title, isInStock)) =>
        title->String.toLowerCase->String.includes(filters.query->String.toLowerCase) &&
          (isInStock || !filters.inStock)
      )
    <ul>
      {found->Array.map(((title, _)) => <li key=title> {title->React.string} </li>)->React.array}
    </ul>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState=Form.empty,
    ~parse=values => Ok(values),
    ~onSubmit=Form.promise(async _ => Ok()),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit role="search">
      <Form.Field field=Query render={Ui.text(~label="Title", ~type_="search")} />
      <Form.Field field=InStock render={Ui.checkbox(~label="In stock")} />
      <Results />
    </form>
  </Form.Provider>
}
