type domElement = Dom.element

module Dom = {
  type element
  @val @scope("document") external createElement: string => element = "createElement"
  @val @scope(("document", "body")) external append: element => unit = "append"
  @val @scope("document") external activeElement: element = "activeElement"
  @send external remove: element => unit = "remove"
  @send external focus: element => unit = "focus"
  @send external click: element => unit = "click"
  @send external requestSubmit: element => unit = "requestSubmit"
  @send @return(nullable)
  external querySelector: (element, string) => option<element> = "querySelector"
  @send external querySelectorAll: (element, string) => array<element> = "querySelectorAll"
  @val @scope("Array") external toArray: array<element> => array<element> = "from"
  @get external textContent: element => string = "textContent"
  @get external value: element => string = "value"
  @get external htmlFor: element => string = "htmlFor"
  @send @return(nullable)
  external getAttribute: (element, string) => option<string> = "getAttribute"
  // Text of an element, without the one of the elements inside it
  let ownText: element => string = %raw(`element =>
    Array.from(element.childNodes).filter(node => node.nodeType === 3).map(node => node.data).join("")
  `)
  external asReactRoot: element => domElement = "%identity"

  // jsdom has no file picker
  let defineFiles: (element, array<'file>) => unit = %raw(`(element, files) => {
    Object.defineProperty(element, "files", {value: files, configurable: true});
  }`)
  let dispatchChange: element => unit = %raw(`element => {
    element.dispatchEvent(new Event("change", {bubbles: true}));
  }`)
  let pressKey: (element, string) => unit = %raw(`(element, key) => {
    element.dispatchEvent(new KeyboardEvent("keydown", {key, bubbles: true, cancelable: true}));
  }`)

  let all = (container, selector) => container->querySelectorAll(selector)->toArray
  let get = (container, selector) => container->querySelector(selector)->Option.getOrThrow

  // Goes through the native setter, otherwise React ignores the event
  let setValue: (element, string) => unit = %raw(`(element, value) => {
    Object.getOwnPropertyDescriptor(Object.getPrototypeOf(element), "value").set.call(element, value);
    element.dispatchEvent(new Event(element.tagName === "SELECT" ? "change" : "input", {bubbles: true}));
  }`)
}

%%raw(`globalThis.IS_REACT_ACT_ENVIRONMENT = true`)

// Every write made in `callback` belongs to the same event
let act = callback => React.act(async () => callback())

let mounted: ref<array<(ReactDOM.Client.Root.t, Dom.element)>> = ref([])

let mount = async element => {
  let container = Dom.createElement("div")
  Dom.append(container)
  let root = ReactDOM.Client.createRoot(container->Dom.asReactRoot)
  mounted := mounted.contents->Array.concat([(root, container)])
  await act(() => root->ReactDOM.Client.Root.render(element))
  container
}

let cleanup = async () => {
  let toClean = mounted.contents
  mounted := []
  await act(() =>
    toClean->Array.forEach(((root, container)) => {
      root->ReactDOM.Client.Root.unmount()
      container->Dom.remove
    })
  )
}

// Exposes the api of a form to the test, refreshed on every render
module Probe = (
  Form: {
    type api
    let useFormExn: unit => api
  },
) => {
  type t = ref<option<Form.api>>
  let make = (): t => ref(None)
  let get = (probe: t) => probe.contents->Option.getOrThrow

  module Capture = {
    @react.component
    let make = (~probe: t) => {
      let form = Form.useFormExn()
      probe := Some(form)
      React.null
    }
  }
}
