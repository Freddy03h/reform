module Line = {
  @react.component
  let make = (~index) => {
    let form = InvoiceForm.useFormExn()

    let moveUp = () => {
      let lines = form.getValues().lines
      let line = lines->Array.getUnsafe(index)
      let others = lines->Array.filterWithIndex((_, i) => i != index)
      form.handleChange(Lines, others->Array.toSpliced(~start=index - 1, ~remove=0, ~insert=[line]))
    }

    <div className="row">
      <LineForm.Field
        field=Label
        render={({value, error, handleChange}) =>
          <div>
            <label>
              {"Item"->React.string}
              <input
                type_="text"
                value
                onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              />
            </label>
            <p role="alert"> {error->Option.getOr("")->React.string} </p>
          </div>}
      />

      <LineForm.Field
        field=Quantity
        render={({value, error, handleChange}) =>
          <div>
            <label>
              {"Quantity"->React.string}
              <input
                type_="text"
                value
                onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              />
            </label>
            <p role="alert"> {error->Option.getOr("")->React.string} </p>
          </div>}
      />

      <LineForm.Field
        field=Price
        render={({value, error, handleChange}) =>
          <div>
            <label>
              {"Price"->React.string}
              <input
                type_="text"
                value
                onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
              />
            </label>
            <p role="alert"> {error->Option.getOr("")->React.string} </p>
          </div>}
      />

      <button
        type_="button"
        className="secondary"
        ariaLabel="Move up"
        disabled={index == 0}
        onClick={_ => moveUp()}
      >
        {"↑"->React.string}
      </button>

      <button
        type_="button"
        className="secondary"
        ariaLabel="Remove"
        onClick={_ => form.arrayRemoveByIndex(Lines, index)}
      >
        {"×"->React.string}
      </button>
    </div>
  }
}

// Only renders when the total changes, not on every keystroke
module Total = {
  @react.component
  let make = () => {
    let form = InvoiceForm.useFormExn()

    let total =
      form->InvoiceForm.useWatch(({lines}) =>
        lines->Array.reduce(0., (total, line) => total +. LineForm.amount(line))
      )

    <output> {`Total: ${total->Float.toFixed(~digits=2)}`->React.string} </output>
  }
}

@react.component
let make = () => {
  let form = InvoiceForm.use(
    ~initialState={
      customer: "",
      lines: [{label: "Notebook", quantity: "2", price: "4.50"}, LineForm.empty],
    },
    ~parse=InvoiceForm.parse,
    ~onSubmit=InvoiceForm.promise(async (invoice: InvoiceForm.invoice) => {
      await Server.save(invoice)
      Ok()
    }),
  )

  <InvoiceForm.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <InvoiceForm.Field
        field=Customer
        render={({value, error, handleChange}) => <>
          <label>
            {"Customer"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <InvoiceForm.Lines> {(~index) => <Line index />} </InvoiceForm.Lines>

      // The error of the array itself, when it is empty
      <InvoiceForm.Field
        field=Lines
        render={({error}) => <p role="alert"> {error->Option.getOr("")->React.string} </p>}
      />

      <button
        type_="button" className="secondary" onClick={_ => form.arrayPush(Lines, LineForm.empty)}
      >
        {"Add a line"->React.string}
      </button>

      <Total />

      <button type_="submit"> {"Send the invoice"->React.string} </button>
    </form>
  </InvoiceForm.Provider>
}
