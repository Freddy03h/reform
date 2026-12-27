open ReactNative
open Style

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
  let form = Form.useForm(
    ~initialState={recipient: "", weight: "", isFragile: false},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async parcel => {
      await Server.save(parcel)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <View>
      // `onChangeText` gives a string: `handleChange` fits as it is
      <Form.Field
        field=Recipient
        render={({value, error, handleChange}) =>
          <View style={styles["field"]}>
            <Text style={styles["label"]}> {"Recipient"->React.string} </Text>
            <TextInput
              style={styles["input"]} value onChangeText=handleChange ariaLabel="Recipient"
            />
            <Text style={styles["error"]}> {error->Option.getOr("")->React.string} </Text>
          </View>}
      />

      <Form.Field
        field=Weight
        render={({value, error, handleChange}) =>
          <View style={styles["field"]}>
            <Text style={styles["label"]}> {"Weight (kg)"->React.string} </Text>
            <TextInput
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

      <Submit />
    </View>
  </Form.Provider>
}
