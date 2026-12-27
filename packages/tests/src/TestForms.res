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

  let parse = rules(_ => [On(Name, Rule.nonEmpty->Rule.withError("name required"))])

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

  let parse = rules(_ => [
    On(Title, Rule.nonEmpty->Rule.withError("title required")),
    On(Child, Rule.optional(Child.parse)),
    On(Items, Rule.array(Child.parse)),
  ])

  let empty = {title: "", subtitle: "", child: None, items: []}

  module Root = {
    @react.component
    let make = (
      ~initialState,
      ~parse=parse,
      ~onSubmit=async _ => Ok(),
      ~sideEffect=?,
      ~onSubmitFail=_ => (),
      ~validationStrategy=ReForm.OnDemand,
      ~children,
    ) => {
      let form = useForm(
        ~initialState,
        ~parse,
        ~onSubmit=sideEffect->Option.getOr(promise(onSubmit)),
        ~onSubmitFail,
        ~validationStrategy,
      )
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
