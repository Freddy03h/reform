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
      <Form.Field field=Title render={Fields.text(~label="Title")} />
      <Form.Field field=Author render={Fields.text(~label="Author")} />
      <Form.Field field=Publisher render={Fields.text(~label="Publisher")} />
      <Form.Field field=Summary render={Fields.textarea(~label="Summary (optional)")} />
      <Form.Field field=Price render={Fields.text(~label="Price")} />

      <Fields.Submit label="Save" />
    </form>
  </Form.Provider>
}
