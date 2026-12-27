// Counts its own renders, to show that a keystroke only renders one input
module Input = {
  @react.component
  let make = (~field: ReForm.fieldInterface<string>, ~label) => {
    let {value, error, handleChange} = field

    let renders = React.useRef(0)
    renders.current = renders.current + 1

    <td>
      <input
        value
        ariaLabel=label
        title=?error
        onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
      />
      <small> {renders.current->Int.toString->React.string} </small>
    </td>
  }
}

// `memo` keeps the table out of the renders of the page: only the field that changed renders.
// React Compiler does it for you.
module Table = {
  @react.component
  let make = () =>
    <div className="scroll">
      <table>
        <tbody>
          <StockForm.Rows>
            {(~index as _) =>
              <tr>
                <StockRowForm.Field field=Name render={field => <Input field label="Name" />} />
                <StockRowForm.Field
                  field=Quantity render={field => <Input field label="Quantity" />}
                />
              </tr>}
          </StockForm.Rows>
        </tbody>
      </table>
    </div>

  let make = React.memo(make)
}

module Total = {
  @react.component
  let make = () => {
    let {rows} = StockForm.useFormExn().values
    let total =
      rows->Array.reduce(0, (total, {quantity}) =>
        total + StockForm.Rule.int(quantity)->Result.getOr(0)
      )

    <output> {`${total->Int.toString} books in stock`->React.string} </output>
  }
}

let books = Array.fromInitializer(~length=200, (index): StockRowForm.state => {
  name: `Book ${(index + 1)->Int.toString}`,
  quantity: Int.mod(index * 7, 30)->Int.toString,
})

@react.component
let make = () => {
  let form = StockForm.useForm(
    ~initialState={rows: books},
    ~parse=StockForm.parse,
    ~onSubmit=StockForm.promise(async values => {
      await Server.save(values)
      Ok()
    }),
    ~validationStrategy=OnChange,
  )

  <StockForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Table />

      <Total />

      <button type_="submit"> {"Save"->React.string} </button>
    </form>
  </StockForm.Provider>
}
