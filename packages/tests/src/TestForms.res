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

  module Nested = MakeNested({
    let schema = schema
  })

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
      nestedOption(~schema=Child.schema, ~validate=Child.ReSchema.check, Child),
      nestedArray(~schema=Child.schema, ~validate=Child.ReSchema.check, Items),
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
    @react.component
    let make = (~children) =>
      <NestedOptionField field=Child nested=Child.Nested.make> {children} </NestedOptionField>
  }

  module NestedItems = {
    @react.component
    let make = (~children) =>
      <NestedArray field=Items nested=Child.Nested.make> {children} </NestedArray>
  }
}
