// 1. The form

module Form = {
  module Lenses = %lenses(
    type state = {
      name: string,
      rating: int,
      tags: array<string>,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let parse = rules(_ => [
    On(Name, Rule.nonEmpty),
    On(Rating, Rule.ensure(rating => rating > 0, "Give it a rating")),
    On(Tags, Rule.ensure(tags => tags->Array.length <= 3, "Three tags at most")),
  ])
}

// 2. The inputs: any component with a value and a function to change it

module Stars = {
  @react.component
  let make = (~value, ~onChange) =>
    <div role="radiogroup" ariaLabel="Rating">
      {[1, 2, 3, 4, 5]
      ->Array.map(star =>
        <button
          key={star->Int.toString}
          type_="button"
          className="star"
          role="radio"
          ariaChecked={star == value ? #"true" : #"false"}
          ariaLabel={`${star->Int.toString} out of 5`}
          onClick={_ => onChange(star)}
        >
          {(star <= value ? "★" : "☆")->React.string}
        </button>
      )
      ->React.array}
    </div>
}

module Tags = {
  @react.component
  let make = (~value, ~onChange) => {
    // What is being typed is not a tag yet: it stays here, out of the form
    let (typed, setTyped) = React.useState(() => "")

    let add = () => {
      let tag = typed->String.trim

      if tag != "" && !(value->Array.includes(tag)) {
        onChange(value->Array.concat([tag]))
      }
      setTyped(_ => "")
    }

    let remove = tag => onChange(value->Array.filter(other => other != tag))

    <>
      <label>
        {"Tags (Enter to add)"->React.string}
        <input
          value=typed
          onChange={event => ReForm.Helpers.handleChange(typed => setTyped(_ => typed), event)}
          onKeyDown={event =>
            if event->ReactEvent.Keyboard.key == "Enter" {
              event->ReactEvent.Keyboard.preventDefault
              add()
            }}
        />
      </label>

      {value
      ->Array.map(tag =>
        <button
          key=tag
          type_="button"
          className="secondary"
          ariaLabel={`Remove ${tag}`}
          onClick={_ => remove(tag)}
        >
          {`${tag} ×`->React.string}
        </button>
      )
      ->React.array}
    </>
  }
}

// 3. The component

@react.component
let make = () => {
  let form = Form.useForm(
    ~initialState={name: "", rating: 0, tags: ["dessert"]},
    ~parse=Form.parse,
    ~onSubmit=Form.promise(async values => {
      await Server.save(values)
      Ok()
    }),
  )

  <Form.Provider value=form>
    <form onSubmit=form.onSubmit noValidate=true>
      <Form.Field
        field=Name
        render={({value, error, handleChange}) => <>
          <label>
            {"Recipe"->React.string}
            <input
              type_="text"
              value
              onChange={event => ReForm.Helpers.handleChange(handleChange, event)}
            />
          </label>
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Rating
        render={({value, error, handleChange}) => <>
          <Stars value onChange=handleChange />
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <Form.Field
        field=Tags
        render={({value, error, handleChange}) => <>
          <Tags value onChange=handleChange />
          <p role="alert"> {error->Option.getOr("")->React.string} </p>
        </>}
      />

      <button type_="submit"> {"Save"->React.string} </button>
    </form>
  </Form.Provider>
}
