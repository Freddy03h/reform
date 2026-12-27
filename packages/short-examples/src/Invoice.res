module Line = {
  @react.component
  let make = (~index) => {
    let form = InvoiceForm.useFormExn()

    let moveUp = () => {
      let lines = form.values.lines
      let line = lines->Array.getUnsafe(index)
      let others = lines->Array.filterWithIndex((_, i) => i != index)
      form.handleChange(Lines, others->Array.toSpliced(~start=index - 1, ~remove=0, ~insert=[line]))
    }

    <div className="row">
      <div>
        <LineForm.Field field=Label render={Fields.text(~label="Item")} />
      </div>
      <div>
        <LineForm.Field field=Quantity render={Fields.text(~label="Quantity")} />
      </div>
      <div>
        <LineForm.Field field=Price render={Fields.text(~label="Price")} />
      </div>

      <Fields.Button label="↑" ariaLabel="Move up" disabled={index == 0} onClick=moveUp />
      <Fields.Button
        label="×" ariaLabel="Remove" onClick={() => form.arrayRemoveByIndex(Lines, index)}
      />
    </div>
  }
}

module Total = {
  @react.component
  let make = () => {
    let {lines} = InvoiceForm.useFormExn().values
    let total = lines->Array.reduce(0., (total, line) => total +. LineForm.amount(line))

    <output> {`Total: ${total->Float.toFixed(~digits=2)}`->React.string} </output>
  }
}

@react.component
let make = () => {
  let form = InvoiceForm.useForm(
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
      <InvoiceForm.Field field=Customer render={Fields.text(~label="Customer")} />

      <InvoiceForm.Lines> {(~index) => <Line index />} </InvoiceForm.Lines>

      // The error of the array itself, when it is empty
      <InvoiceForm.Field field=Lines render={({error}) => <Fields.Error message=error />} />

      <Fields.Button label="Add a line" onClick={() => form.arrayPush(Lines, LineForm.empty)} />

      <Total />

      <Fields.Submit label="Send the invoice" />
    </form>
  </InvoiceForm.Provider>
}
