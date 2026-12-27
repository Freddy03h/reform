// 1. The form: the same as on the web

type parcel = {
  weight: float,
  isFragile: bool,
  recipient: string,
  city: string,
}

module Form = {
  module Lenses = %lenses(
    type state = {
      weight: string,
      isFragile: bool,
      recipient: string,
      city: string,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = parser((values, {check}) => {
    let weight = check(Weight, Rule.float)
    let recipient = check(Recipient, Rule.nonEmpty)
    let city = check(City, Rule.nonEmpty)

    switch (weight, recipient, city) {
    | (Some(weight), Some(recipient), Some(city)) =>
      Some(({weight, isFragile: values.isFragile, recipient, city}: parcel))
    | _ => None
    }
  })
}

// 2. The component

@react.component
let make = () => {
  let weightInput = ReactNative.TextInput.useRef()
  let recipientInput = ReactNative.TextInput.useRef()
  let cityInput = ReactNative.TextInput.useRef()

  // A rule refused the input
  let focusFirstError = (form: Form.api) =>
    if form.getFieldError(Weight) != None {
      NativeFields.focus(weightInput)
    } else if form.getFieldError(Recipient) != None {
      NativeFields.focus(recipientInput)
    } else if form.getFieldError(City) != None {
      NativeFields.focus(cityInput)
    }

  let form = Form.useForm(
    ~initialState={weight: "", isFragile: false, recipient: "", city: ""},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async parcel => {
      await Server.save(parcel)
      Ok()
    }),
    ~onSubmitFail=focusFirstError,
  )

  <Form.Provider value=form>
    <ReactNative.View>
      <Form.Field
        field=Weight
        render={NativeFields.text(
          ~label="Weight (kg)",
          ~inputRef=weightInput,
          ~keyboardType=#"decimal-pad",
        )}
      />
      <Form.Field field=IsFragile render={NativeFields.switch_(~label="Fragile")} />
      <Form.Field
        field=Recipient
        render={NativeFields.text(
          ~label="Recipient",
          ~inputRef=recipientInput,
          ~returnKeyType=#next,
          ~onEnter=() => NativeFields.focus(cityInput),
        )}
      />
      <Form.Field
        field=City
        render={NativeFields.text(
          ~label="City",
          ~inputRef=cityInput,
          ~returnKeyType=#go,
          ~onEnter=form.submit,
        )}
      />

      <NativeFields.Submit label="Send the parcel" onPress=form.submit />
    </ReactNative.View>
  </Form.Provider>
}
