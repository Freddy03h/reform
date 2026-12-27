module Form = {
  module Lenses = %lenses(type state = {name: string, rating: int, tags: array<string>})
  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty),
    On(Rating, Rule.ensure(rating => rating > 0, "Give it a rating")),
    On(Tags, Rule.ensure(tags => tags->Array.length <= 3, "Three tags at most")),
  ])
}

// Any component with a value and a change function is an input
module Stars = {
  @react.component
  let make = (~field as {value, error, handleChange, name}: Ui.field<int>) =>
    <Ui.Frame name label="Rating" ?error>
      <div id=name role="radiogroup" ariaLabel="Rating">
        {[1, 2, 3, 4, 5]
        ->Array.map(star =>
          <button
            key={star->Int.toString}
            type_="button"
            className="star"
            role="radio"
            ariaChecked={star == value ? #"true" : #"false"}
            ariaLabel={`${star->Int.toString} out of 5`}
            onClick={_ => handleChange(star)}
          >
            {(star <= value ? "★" : "☆")->React.string}
          </button>
        )
        ->React.array}
      </div>
    </Ui.Frame>
}

module Tags = {
  @react.component
  let make = (~field as {value, error, handleChange, name}: Ui.field<array<string>>) => {
    // What is being typed is not a value of the form yet: it stays here
    let (typed, setTyped) = React.useState(() => "")
    let add = () => {
      let tag = typed->String.trim
      if tag != "" && !(value->Array.includes(tag)) {
        handleChange(value->Array.concat([tag]))
      }
      setTyped(_ => "")
    }

    <Ui.Frame name label="Tags (Enter to add)" ?error>
      <div>
        {value
        ->Array.map(tag =>
          <Ui.Button
            key=tag
            label={`Remove ${tag}`}
            onClick={() => handleChange(value->Array.filter(other => other != tag))}
          >
            {`${tag} ×`->React.string}
          </Ui.Button>
        )
        ->React.array}
      </div>
      <input
        id=name
        value=typed
        onChange={event => setTyped(Ui.valueOf(event))}
        onKeyDown={event =>
          if event->ReactEvent.Keyboard.key == "Enter" {
            event->ReactEvent.Keyboard.preventDefault
            add()
          }}
      />
    </Ui.Frame>
  }
}

@react.component
let make = () => {
  let form = Form.use(
    ~initialState={name: "", rating: 0, tags: ["dessert"]},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field field=Name render={Ui.text(~label="Recipe")} />
      <Form.Field field=Rating render={field => <Stars field />} />
      <Form.Field field=Tags render={field => <Tags field />} />
      <Ui.Submit />
    </form>
  </Form.Provider>
}
