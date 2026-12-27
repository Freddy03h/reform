// 1. The form: only the price is converted

module Form = {
  module Lenses = %lenses(
    type state = {
      title: string,
      author: string,
      publisher: string,
      summary: string,
      price: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = parser((values, {check, rules}) => {
    // Sent as they were typed
    rules([On(Title, Rule.nonEmpty), On(Author, Rule.nonEmpty), On(Publisher, Rule.nonEmpty)])

    // Converted
    check(Price, Rule.float)->Option.map(price => (values, price))
  })
}

// 2. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={title: "", author: "", publisher: "", summary: "", price: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async ((values, price): (Form.state, float)) => {
      await Server.save({
        "title": values.title,
        "author": values.author,
        "publisher": values.publisher,
        "summary": values.summary,
        "price": price,
      })
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Title
        render={({value, error, handleChange}) => <>
          <label>
            {"Title"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Author
        render={({value, error, handleChange}) => <>
          <label>
            {"Author"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Publisher
        render={({value, error, handleChange}) => <>
          <label>
            {"Publisher"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Summary
        render={({value, error, handleChange}) => <>
          <label>
            {"Summary (optional)"->React.string}
            <textarea value onChange={event => ReForm.Helpers.handleChange(handleChange, event)} />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Price
        render={({value, error, handleChange}) => <>
          <label>
            {"Price"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <button type_="submit"> {"Save"->React.string} </button>
    </form>
  </Form.Provider>
}
