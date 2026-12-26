type input = {value: string}
external toInput: {..} => input = "%identity"

let handleChange = (handleChange, event) =>
  handleChange((event->ReactEvent.Form.target->toInput).value)

let handleSubmit = (handleSubmit, event) => {
  event->ReactEvent.Form.preventDefault
  handleSubmit()
}
