// What a form does with the recent parts of React: Server Components, Server Functions, transitions
open Vitest
open TestUtils

type output = {stdout: string}
@module("node:child_process")
external run: (string, array<string>, {"encoding": string}) => output = "spawnSync"
@val external node: string = "process.execPath"

module Form = Examples.LineForm

let empty = Form.empty
let good: Form.state = {label: "Pen", quantity: "2", price: "1.5"}

// Runs in another process, as Vitest loads React for the browser
let parseOnServer = async values => {
  let file = "./packages/examples/src/LineForm.res.mjs"
  let code = `
    const React = await import("react");
    const {parse} = await import("${file}");
    const result = parse(${JSON.stringifyAny(values)->Option.getOrThrow});
    console.log(JSON.stringify([React.createContext === undefined, result]));
  `
  let args = ["--conditions=react-server", "--input-type=module", "--eval", code]
  run(node, args, {"encoding": "utf8"}).stdout->JSON.parseOrThrow
}
external json: 'a => JSON.t = "%identity"

test("the rules of a form run in React Server Components", async () => {
  expect(await parseOnServer(good))->toEqual(json((true, Form.parse(good))))
  expect(await parseOnServer(empty))->toEqual(json((true, Form.parse(empty))))
})

// A Server Function: it receives what was typed, and trusts nothing
let received = ref([])
let save = async values => {
  received := received.contents->Array.concat([values])
  switch Form.parse(values) {
  | Ok({quantity}) if quantity > 10 => Error([Form.issue(Quantity, "Only 10 left")])
  | Ok(_) => Ok()
  | Error(issues) => Error(issues)
  }
}

let answer = ref(_ => ())

module Page = {
  @react.component
  let make = (~initialState, ~parse, ~onSubmit) => {
    let form = Form.useForm(~initialState, ~parse, ~onSubmit)

    <Form.Provider value=form>
      <form onSubmit=form.onSubmit>
        <Form.Field
          field=Quantity render={({error}) => <p> {error->Option.getOr("")->React.string} </p>}
        />
        <button type_="submit"> {"Save"->React.string} </button>
      </form>
    </Form.Provider>
  }
}

let submit = page => act(() => page->Dom.get("button")->Dom.click)

test("a Server Function checks the same values again, and answers on a field", async () => {
  // The browser only checks: the server receives what was typed, and converts it
  let parse = values => Form.parse(values)->Result.map(_ => values)
  let initialState = {...good, quantity: "12"}
  let page = await mount(<Page initialState parse onSubmit={Form.promise(save)} />)
  await submit(page)
  expect(received.contents)->toEqual([initialState])
  expect(page->Dom.get("p")->Dom.textContent)->toEqual("Only 10 left")
  await cleanup()
})

test("useOptimistic shows the value while it is sent, and drops it when refused", async () => {
  module List = {
    @react.component
    let make = () => {
      let (lines, setLines) = React.useState(() => ["Book"])
      let (shown, show) = React.useOptimistic(lines, ~updateFn=(lines, label) =>
        lines->Array.concat([label])
      )

      let onSubmit = ({output: line, send}: Form.submission<Form.line>) => {
        React.startTransitionAsync(async () => {
          show(`${line.label}…`)
          let saved = await Promise.make((resolve, _) => answer := resolve)
          if saved {
            React.startTransition(() => setLines(lines => lines->Array.concat([line.label])))
            send(Saved)
          } else {
            send(Failed("Not saved"))
          }
        })
        None
      }

      <>
        <output> {shown->Array.join(", ")->React.string} </output>
        <Page initialState=good parse=Form.parse onSubmit />
      </>
    }
  }

  let page = await mount(<List />)
  let shown = () => page->Dom.get("output")->Dom.textContent
  expect(shown())->toEqual("Book")
  await submit(page)
  expect(shown())->toEqual("Book, Pen…")
  await act(() => answer.contents(false))
  expect(shown())->toEqual("Book")
  await submit(page)
  expect(shown())->toEqual("Book, Pen…")
  await act(() => answer.contents(true))
  expect(shown())->toEqual("Book, Pen")
  await cleanup()
})
