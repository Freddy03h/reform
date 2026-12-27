module Row = {
  module Lenses = %lenses(type state = {name: string, quantity: string})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Name, Rule.nonEmpty), On(Quantity, Rule.int)])
}

module Form = {
  module Lenses = %lenses(type state = {rows: array<Row.state>})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [On(Rows, Rule.array(Row.parse))])

  module NestedRows = {
    let make = nestedArrayField(Rows, Row.nested)
  }
}

let rows = Array.fromInitializer(~length=200, (index): Row.state => {
  name: `Book ${(index + 1)->Int.toString}`,
  quantity: Int.mod(index * 7, 30)->Int.toString,
})

module Total = {
  @react.component
  let make = () => {
    let total =
      Form.useFormExn()->Form.useWatch(({rows}) =>
        rows->Array.reduce(0, (total, {quantity}) =>
          total + Row.Rule.int(quantity)->Result.getOr(0)
        )
      )
    <output> {`${total->Int.toString} books in stock`->React.string} </output>
  }
}

// Counts its own renders, to show that a keystroke only renders one input
module Input = {
  @react.component
  let make = (~field: Ui.field<string>, ~label) => {
    let renders = React.useRef(0)
    renders.current = renders.current + 1
    <td>
      <input
        name=field.name
        value=field.value
        ariaLabel=label
        ariaInvalid={Ui.invalid(field.error)}
        title=?field.error
        onChange={event => field.handleChange(Ui.valueOf(event))}
      />
      <small> {renders.current->Int.toString->React.string} </small>
    </td>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={rows: rows},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
    ~validationStrategy=OnChange,
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <div className="scroll">
        <table>
          <tbody>
            <Form.NestedRows>
              {(~index as _) =>
                <tr>
                  <Row.Field field=Name render={field => <Input field label="Name" />} />
                  <Row.Field field=Quantity render={field => <Input field label="Quantity" />} />
                </tr>}
            </Form.NestedRows>
          </tbody>
        </table>
      </div>
      <Total />
      <Ui.Submit />
    </form>
  </Form.Provider>
}
