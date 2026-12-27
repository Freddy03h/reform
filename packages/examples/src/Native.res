open ReactNative
open Style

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

// 2. The styles

let styles = StyleSheet.create({
  "field": s({marginBottom: 12.->dp}),
  "label": s({fontWeight: #600, marginBottom: 4.->dp}),
  "input": s({borderWidth: 1., borderColor: "#8d8387", borderRadius: 4.->dp, padding: 10.->dp}),
  "error": s({color: "#c40f46"}),
  "row": s({flexDirection: #row, alignItems: #center, gap: 10.->dp, marginBottom: 16.->dp}),
  "button": s({backgroundColor: "#c40f46", borderRadius: 4.->dp, padding: 12.->dp}),
  "buttonText": s({color: "white", fontWeight: #600, textAlign: #center}),
})

// 3. The components

let focus = (input: TextInput.ref) =>
  input.current->Nullable.toOption->Option.forEach(TextInput.focus)

module Submit = {
  @react.component
  let make = () => {
    let form = Form.useFormExn()
    let {formState} = ReForm.useStatus()
    let isSending = formState == Submitting

    // There is no <form> element: the button calls `submit`
    <Pressable
      style={_ => styles["button"]} role=#button disabled=isSending onPress={_ => form.submit()}
    >
      {_ =>
        <Text style={styles["buttonText"]}>
          {(isSending ? "Sending…" : "Send the parcel")->React.string}
        </Text>}
    </Pressable>
  }
}

@react.component
let make = () => {
  let weightInput = TextInput.useRef()
  let recipientInput = TextInput.useRef()
  let cityInput = TextInput.useRef()

  // A rule refused the input
  let focusFirstError = (form: Form.api) =>
    if form.getFieldError(Weight) != None {
      focus(weightInput)
    } else if form.getFieldError(Recipient) != None {
      focus(recipientInput)
    } else if form.getFieldError(City) != None {
      focus(cityInput)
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
    <View>
      // `onChangeText` gives a string: `handleChange` fits as it is
      <Form.Field
        field=Weight
        render={({value, error, handleChange}) =>
          <View style={styles["field"]}>
            <Text style={styles["label"]}> {"Weight (kg)"->React.string} </Text>
            <TextInput
              ref=weightInput
              style={styles["input"]}
              value
              onChangeText=handleChange
              ariaLabel="Weight (kg)"
              keyboardType=#"decimal-pad"
            />
            <Text style={styles["error"]}> {error->Option.getOr("")->React.string} </Text>
          </View>}
      />

      <Form.Field
        field=IsFragile
        render={({value, handleChange}) =>
          <View style={styles["row"]}>
            <Switch value onValueChange=handleChange ariaLabel="Fragile" />
            <Text> {"Fragile"->React.string} </Text>
          </View>}
      />

      // The key of the keyboard goes to the next input… (the numeric keyboard of iOS has no such key)
      <Form.Field
        field=Recipient
        render={({value, error, handleChange}) =>
          <View style={styles["field"]}>
            <Text style={styles["label"]}> {"Recipient"->React.string} </Text>
            <TextInput
              ref=recipientInput
              style={styles["input"]}
              value
              onChangeText=handleChange
              ariaLabel="Recipient"
              returnKeyType=#next
              submitBehavior=#submit
              onSubmitEditing={_ => focus(cityInput)}
            />
            <Text style={styles["error"]}> {error->Option.getOr("")->React.string} </Text>
          </View>}
      />

      // … and the last one submits
      <Form.Field
        field=City
        render={({value, error, handleChange}) =>
          <View style={styles["field"]}>
            <Text style={styles["label"]}> {"City"->React.string} </Text>
            <TextInput
              ref=cityInput
              style={styles["input"]}
              value
              onChangeText=handleChange
              ariaLabel="City"
              returnKeyType=#go
              submitBehavior=#submit
              onSubmitEditing={_ => form.submit()}
            />
            <Text style={styles["error"]}> {error->Option.getOr("")->React.string} </Text>
          </View>}
      />

      <Submit />
    </View>
  </Form.Provider>
}
