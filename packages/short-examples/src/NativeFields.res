// The same idea as `Fields`, with the components of React Native

open ReactNative
open Style

let styles = StyleSheet.create({
  "field": s({marginBottom: 12.->dp}),
  "label": s({fontWeight: #600, marginBottom: 4.->dp}),
  "input": s({borderWidth: 1., borderColor: "#8d8387", borderRadius: 4.->dp, padding: 10.->dp}),
  "error": s({color: "#c40f46"}),
  "row": s({flexDirection: #row, alignItems: #center, gap: 10.->dp, marginBottom: 16.->dp}),
  "button": s({backgroundColor: "#c40f46", borderRadius: 4.->dp, padding: 12.->dp}),
  "buttonText": s({color: "white", fontWeight: #600, textAlign: #center}),
})

let focus = (input: TextInput.ref) =>
  input.current->Nullable.toOption->Option.forEach(TextInput.focus)

// `onEnter` is what the key of the keyboard does: go to the next input, or submit
let text = (~label, ~inputRef=?, ~keyboardType=?, ~returnKeyType=?, ~onEnter=() => ()) =>
  ({value, error, handleChange}: ReForm.fieldInterface<string>) =>
    <View style={styles["field"]}>
      <Text style={styles["label"]}> {label->React.string} </Text>
      <TextInput
        ref=?inputRef
        style={styles["input"]}
        value
        onChangeText=handleChange
        ariaLabel=label
        ?keyboardType
        ?returnKeyType
        submitBehavior=#submit
        onSubmitEditing={_ => onEnter()}
      />
      <Text style={styles["error"]}> {error->Option.getOr("")->React.string} </Text>
    </View>

let switch_ = (~label) =>
  ({value, handleChange}: ReForm.fieldInterface<bool>) =>
    <View style={styles["row"]}>
      <Switch value onValueChange=handleChange ariaLabel=label />
      <Text> {label->React.string} </Text>
    </View>

// There is no <form> element: the button receives the `submit` of the form
module Submit = {
  @react.component
  let make = (~label, ~onPress) => {
    let {formState} = ReForm.useStatus()
    let isSending = formState == Submitting

    <Pressable
      style={_ => styles["button"]} role=#button disabled=isSending onPress={_ => onPress()}
    >
      {_ =>
        <Text style={styles["buttonText"]}>
          {(isSending ? "Sending…" : label)->React.string}
        </Text>}
    </Pressable>
  }
}
