type input = {value: string}
// The type of an event target depends on the version of @rescript/react
external toInput: 'target => input = "%identity"

let handleChange = (handleChange, event) =>
  handleChange((event->ReactEvent.Form.target->toInput).value)

let handleSubmit = (handleSubmit, event) => {
  event->ReactEvent.Form.preventDefault
  handleSubmit()
}
