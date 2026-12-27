// One form, checked by the schemas of three libraries
open Vitest
open TestUtils

module StandardSchema = ReForm.StandardSchema

module Line = {
  module Lenses = %lenses(type state = {label: string})
  include Lenses
  include ReForm.Make(Lenses)
}

module Form = {
  module Lenses = %lenses(
    type state = {
      title: string,
      price: string,
      password: string,
      again: string,
      lines: array<Line.state>,
    }
  )
  include Lenses
  include ReForm.Make(Lenses)

  module Lines = {
    let make = nestedArrayField(Lines, Line.nested)
  }
}

type product = {
  title: string,
  price: float,
  password: string,
  again: string,
  lines: array<Line.state>,
}

external fromSury: S.t<'output> => StandardSchema.t<'input, 'output> = "%identity"
@module("./schemas.mjs") external zod: StandardSchema.t<Form.state, product> = "zod"
@module("./schemas.mjs") external valibot: StandardSchema.t<Form.state, product> = "valibot"
@module("./schemas.mjs") external slow: StandardSchema.t<string, string> = "slow"

let sury = {
  let text = S.string->S.minLength(1, ~message="Required")
  let price = S.string->S.to(S.float->S.meta({errorMessage: {catchAll: "Not a number"}}))
  let line = S.schema((s): Line.state => {label: s.matches(text)})

  S.schema((s): product => {
    title: s.matches(text),
    price: s.matches(price),
    password: s.matches(S.string),
    again: s.matches(S.string),
    lines: s.matches(S.array(line)),
  })->S.refine(
    ({password, again}) => password == again,
    ~error="The passwords differ",
    ~path=S.Path.fromArray(["again"]),
  )
}

let good: Form.state = {
  title: "Pen",
  price: "12.5",
  password: "a",
  again: "a",
  lines: [{label: "Blue"}],
}

let sent = ref(None)

module Page = {
  let show = (field: ReForm.fieldInterface<'value>) =>
    <p> {`${field.name}: ${field.error->Option.getOr("")}`->React.string} </p>

  @react.component
  let make = (~parse, ~initialState) => {
    let onSubmit = Form.promise(async (product: product) => {
      sent := Some(product)
      Ok()
    })
    let form = Form.useForm(~initialState, ~parse, ~onSubmit)

    <Form.Provider value=form>
      <form onSubmit=form.onSubmit>
        <Form.Field field=Title render=show />
        <Form.Field field=Price render=show />
        <Form.Field field=Again render=show />
        <Form.Lines> {(~index as _) => <Line.Field field=Label render=show />} </Form.Lines>
        <button type_="submit"> {"Save"->React.string} </button>
      </form>
    </Form.Provider>
  }
}

let submit = async (parse, initialState) => {
  sent := None
  let page = await mount(<Page parse initialState />)
  await act(() => page->Dom.get("button")->Dom.click)
  page
  ->Dom.all("p")
  ->Array.map(Dom.textContent)
  ->Array.filter(text => !(text->String.endsWith(": ")))
}

afterEach(cleanup)

[("Sury", sury->fromSury), ("Zod", zod), ("Valibot", valibot)]->Array.forEach(((name, schema)) => {
  let parse = StandardSchema.rule(schema)

  describe(name, () => {
    test(
      "shows each error on its field, in an array too",
      async () => {
        let lines: array<Line.state> = [{label: "Blue"}, {label: ""}]
        expect(await submit(parse, {...good, title: "", price: "12abc", lines}))->toEqual([
          "Title: Required",
          "Price: Not a number",
          "Lines.1.Label: Required",
        ])
        expect(sent.contents)->toEqual(None)
      },
    )

    test(
      "compares two fields",
      async () => {
        expect(await submit(parse, {...good, again: "b"}))->toEqual(["Again: The passwords differ"])
      },
    )

    test(
      "sends what the schema gives",
      async () => {
        expect(await submit(parse, good))->toEqual([])
        expect(sent.contents)->toEqual(
          Some({title: "Pen", price: 12.5, password: "a", again: "a", lines: [{label: "Blue"}]}),
        )
      },
    )
  })
})

test("a schema for one field, among the rules", async () => {
  let price = S.string->S.to(S.float)->S.refine(price => price > 0., ~error="Free?")->fromSury
  let parse = Form.rules(_ => [
    On(Title, Form.Rule.nonEmpty),
    On(Price, StandardSchema.rule(price)),
  ])

  expect(parse(good))->toEqual(Ok(good))
  expect(parse({...good, title: "", price: "0"}))->toEqual(
    Error([Form.issue(Title, "Required"), Form.issue(Price, "Free?")]),
  )
})

type payment = Card(Line.state) | Cash
type order = {payment: payment}

test("the content of a constructor has the path of its nested form", async () => {
  let line = S.schema((s): Line.state => {label: s.matches(S.string->S.minLength(1, ~message="?"))})
  let payment = S.union([S.schema(s => Card(s.matches(line))), S.literal(Cash)])
  let rule = StandardSchema.rule(S.schema(s => {payment: s.matches(payment)})->fromSury)

  expect(rule({payment: Cash}))->toEqual(Ok({payment: Cash}))
  expect(rule({payment: Card({label: ""})}))->toEqual(
    Error([{path: [Name("Payment"), Name("Label")], message: "?"}]),
  )
})

test("an optional output stays an option", async () => {
  let rule: Form.Rule.t<option<string>, option<string>> = StandardSchema.rule(
    S.option(S.string)->fromSury,
  )
  expect((rule(None), rule(Some("a"))))->toEqual((Ok(None), Ok(Some("a"))))
})

test("an asynchronous schema is refused with an explanation", async () => {
  expect(StandardSchema.rule(slow)("a"))->toEqual(
    Form.Rule.error("This schema is asynchronous, ReForm needs an answer at once"),
  )
})
