// What a form does with the recent parts of React: Server Components, Server Functions, transitions
open Vitest
open TestUtils

type output = {stdout: string}
@module("node:child_process")
external run: (string, array<string>, {"encoding": string}) => output = "spawnSync"
@val external node: string = "process.execPath"

// Runs in another process, as Vitest loads React for the browser. Gives a result as JSON.
let runOnServer = async (~file, ~call, values) => {
  let code = `
    const React = await import("react");
    const example = await import("./packages/examples/src/${file}.res.mjs");
    const result = await example.${call}(${JSON.stringifyAny(values)->Option.getOrThrow});
    console.log(JSON.stringify([React.createContext === undefined, result]));
  `
  let args = ["--conditions=react-server", "--input-type=module", "--eval", code]
  run(node, args, {"encoding": "utf8"}).stdout->JSON.parseOrThrow
}
external json: 'a => JSON.t = "%identity"

module Form = Examples.LineForm

let empty = Form.empty
let good: Form.state = {label: "Pen", quantity: "2", price: "1.5"}

test("the rules of a form run in React Server Components", async () => {
  let parse = values => runOnServer(~file="LineForm", ~call="parse", values)
  expect(await parse(good))->toEqual(json((true, Form.parse(good))))
  expect(await parse(empty))->toEqual(json((true, Form.parse(empty))))
})

module Ticket = Examples.TicketForm

test("a Server Function refuses what the browser would not send", async () => {
  let reserve = (values: Ticket.state) =>
    runOnServer(~file="TicketActions", ~call="reserve", values)
  let bad: Ticket.state = {email: "ada", seats: "-1"}
  expect(await reserve(bad))->toEqual(json((true, Ticket.parse(bad))))
  expect(await reserve({email: "ada@example.com", seats: "5"}))->toEqual(
    json((true, Error([Ticket.issue(Seats, "Only 4 left")]))),
  )
})

let answer = ref(_ => ())

module Page = {
  @react.component
  let make = (~onSubmit) => {
    let form = Form.useForm(~initialState=good, ~parse=Form.parse, ~onSubmit)

    <Form.Provider value=form>
      <form onSubmit=form.onSubmit>
        <button type_="submit"> {"Save"->React.string} </button>
      </form>
    </Form.Provider>
  }
}

let submit = page => act(() => page->Dom.get("button")->Dom.click)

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
        <Page onSubmit />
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
