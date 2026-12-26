// Minimal forms used by the tests
module Child = {
  module Lenses = %lenses(
    type state = {
      name: string,
      note: string,
      tags: array<string>,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let schema = {
    open Validation
    schema([nonEmpty(~error="name required", Name)])
  }

  let nested = makeNested(schema)

  let empty = {name: "", note: "", tags: []}
}

module Parent = {
  module Lenses = %lenses(
    type state = {
      title: string,
      subtitle: string,
      child: option<Child.state>,
      items: array<Child.state>,
    }
  )

  include Lenses
  include ReForm.Make(Lenses)

  let schema = {
    open Validation
    schema([
      nonEmpty(~error="title required", Title),
      nestedOption(Child.nested.check, Child),
      nestedArray(Child.nested.check, Items),
    ])
  }

  let empty = {title: "", subtitle: "", child: None, items: []}

  module Root = {
    @react.component
    let make = (
      ~initialState,
      ~schema=schema,
      ~onSubmit=async _ => Ok(),
      ~onSubmitFail=_ => (),
      ~validationStrategy=ReForm.OnDemand,
      ~children,
    ) => {
      let form = use(~initialState, ~schema, ~onSubmit, ~onSubmitFail, ~validationStrategy)
      <Provider value=form> {children} </Provider>
    }
  }

  module NestedChild = {
    let make = nestedOptionField(Child, Child.nested)
  }

  module NestedItems = {
    let make = nestedArrayField(Items, Child.nested)
  }
}
