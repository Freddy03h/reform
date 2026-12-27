// 1. The form: the same as on the web

type parcel = {recipient: string, weight: float, isFragile: bool}

module Form = {
  module Lenses = %lenses(
    type state = {
      recipient: string,
      weight: string,
      isFragile: bool,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = parser((values, {check}) => {
    let recipient = check(Recipient, Rule.nonEmpty)
    let weight = check(Weight, Rule.float)

    switch (recipient, weight) {
    | (Some(recipient), Some(weight)) =>
      Some(({recipient, weight, isFragile: values.isFragile}: parcel))
    | _ => None
    }
  })
}

// 2. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={recipient: "", weight: "", isFragile: false},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async parcel => {
      await Server.save(parcel)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <ReactNative.View>
      <Form.Field field=Recipient render={NativeFields.text(~label="Recipient")} />
      <Form.Field
        field=Weight render={NativeFields.text(~label="Weight (kg)", ~keyboardType=#"decimal-pad")}
      />
      <Form.Field field=IsFragile render={NativeFields.switch_(~label="Fragile")} />

      <NativeFields.Submit label="Send the parcel" onPress=form.submit />
    </ReactNative.View>
  </Form.Provider>
}
