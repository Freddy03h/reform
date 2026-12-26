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

  let parse = parser((values, {check}) =>
    check(Name, Rule.nonEmpty->Rule.withError("name required"))->Option.map(_ => values)
  )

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

  let parse = parser((values, {check}) =>
    switch (
      check(Title, Rule.nonEmpty->Rule.withError("title required")),
      check(Child, Rule.optional(Child.parse)),
      check(Items, Rule.list(Child.parse)),
    ) {
    | (Some(_), Some(_), Some(_)) => Some(values)
    | _ => None
    }
  )

  let empty = {title: "", subtitle: "", child: None, items: []}

  module Root = {
    @react.component
    let make = (
      ~initialState,
      ~parse=parse,
      ~onSubmit=async _ => Ok(),
      ~onSubmitFail=_ => (),
      ~validationStrategy=ReForm.OnDemand,
      ~children,
    ) => {
      let form = use(~initialState, ~parse, ~onSubmit, ~onSubmitFail, ~validationStrategy)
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
