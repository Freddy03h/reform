open Vitest
open TestUtils
open TestForms

module ParentProbe = Probe(Parent)
module ChildProbe = Probe(Child)

afterEach(cleanup)

let valid: Parent.state = {...Parent.empty, title: "Title"}
let named = (name): Child.state => {...Child.empty, name}

let mountParent = async (
  ~initialState,
  ~schema=?,
  ~onSubmit=?,
  ~onSubmitFail=?,
  ~validationStrategy=?,
  ~children=React.null,
) => {
  let probe = ParentProbe.make()
  let _ = await mount(
    <Parent.Root initialState ?schema ?onSubmit ?onSubmitFail ?validationStrategy>
      <ParentProbe.Capture probe />
      {children}
    </Parent.Root>,
  )
  () => ParentProbe.get(probe)
}

let mountWithChild = async (~initialState, ~onSubmit=?) => {
  let probe = ChildProbe.make()
  let parent = await mountParent(
    ~initialState,
    ~onSubmit?,
    ~children=<Parent.NestedChild>
      <ChildProbe.Capture probe />
    </Parent.NestedChild>,
  )
  (parent, () => ChildProbe.get(probe))
}

describe("ReForm: submit", () => {
  test("a valid form is sent once, with its values", async () => {
    let sent = ref([])
    let form = await mountParent(
      ~initialState=valid,
      ~onSubmit=({state}) => sent := sent.contents->Array.concat([state.values]),
    )
    await act(() => form().submit())
    expect(sent.contents)->toEqual([valid])
  })

  test("an invalid form is not sent and reports the failure", async () => {
    let (sent, failed) = (ref(0), ref(0))
    let form = await mountParent(
      ~initialState=Parent.empty,
      ~onSubmit=_ => sent := sent.contents + 1,
      ~onSubmitFail=_ => failed := failed.contents + 1,
    )
    await act(() => form().submit())
    expect((sent.contents, failed.contents))->toEqual((0, 1))
    expect(form().formState)->toEqual(Errored)
    expect(form().getFieldError(Title))->toEqual(Some("title required"))
  })

  test("a corrected field has no error once sent again", async () => {
    let sent = ref(0)
    let form = await mountParent(
      ~initialState=Parent.empty,
      ~onSubmit=_ => sent := sent.contents + 1,
    )
    await act(() => form().submit())
    await act(() => form().handleChange(Title, "Title"))
    await act(() => form().submit())
    expect(form().getFieldError(Title))->toEqual(None)
    expect(sent.contents)->toEqual(1)
  })

  test("raiseSubmitFailed exposes the message", async () => {
    let form = await mountParent(~initialState=valid)
    await act(() => form().raiseSubmitFailed(Some("server")))
    expect(form().formState)->toEqual(SubmitFailed(Some("server")))
  })

  knownDefect("isSubmitting is true after submitting", async () => {
    let form = await mountParent(~initialState=valid)
    await act(() => form().submit())
    expect(form().isSubmitting)->toEqual(true)
  })
})

describe("ReForm: writes at the root", () => {
  test("two writes in the same event are both kept", async () => {
    let form = await mountParent(~initialState=Parent.empty)
    await act(
      () => {
        let {handleChange, arrayPush} = form()
        handleChange(Title, "T")
        handleChange(Subtitle, "S")
        arrayPush(Items, named("a"))
        arrayPush(Items, named("b"))
      },
    )
    let {title, subtitle, items} = form().values
    expect((title, subtitle, items->Array.map(i => i.name)))->toEqual(("T", "S", ["a", "b"]))
  })

  test("array operations", async () => {
    let form = await mountParent(~initialState={...valid, items: ["a", "b", "c"]->Array.map(named)})
    let names = () => form().values.items->Array.map(i => i.name)
    await act(() => form().arrayUpdateByIndex(~field=Items, ~index=1, named("B")))
    expect(names())->toEqual(["a", "B", "c"])
    await act(() => form().arrayRemoveByIndex(Items, 0))
    expect(names())->toEqual(["B", "c"])
    await act(() => form().arrayRemoveBy(Items, i => i.name == "c"))
    expect(names())->toEqual(["B"])
  })

  test("a change makes the form dirty, resetForm restores it", async () => {
    let form = await mountParent(~initialState=Parent.empty)
    await act(() => form().handleChange(Subtitle, "S"))
    expect(form().isDirty)->toEqual(true)
    await act(() => form().submit())
    await act(() => form().resetForm())
    expect(form().values)->toEqual(Parent.empty)
    expect(form().isPristine)->toEqual(true)
    expect(form().getFieldError(Title))->toEqual(None)
  })

  knownDefect("adding to an array makes the form dirty", async () => {
    let form = await mountParent(~initialState=valid)
    await act(() => form().arrayPush(Items, named("a")))
    expect(form().isDirty)->toEqual(true)
  })
})

describe("ReForm: validation", () => {
  let twoRules = {
    open Parent.Validation
    schema([
      string(~min=2, ~minError="too short", ~max=3, ~maxError="too long", Title),
      nonEmpty(~error="subtitle required", Subtitle),
    ])
  }

  test("validateField applies every rule of the field", async () => {
    let form = await mountParent(
      ~initialState={...Parent.empty, title: "way too long"},
      ~schema=twoRules,
    )
    await act(() => form().validateField(Title))
    expect(form().getFieldError(Title))->toEqual(Some("too long"))
  })

  test("OnDemand does not validate while typing, OnChange does", async () => {
    let errorAfterClearing = async validationStrategy => {
      let form = await mountParent(~initialState=valid, ~validationStrategy)
      await act(() => form().handleChange(Title, ""))
      form().getFieldError(Title)
    }
    expect(await errorAfterClearing(OnDemand))->toEqual(None)
    expect(await errorAfterClearing(OnChange))->toEqual(Some("title required"))
  })

  knownDefect("validateFields applies every rule of the field", async () => {
    let form = await mountParent(
      ~initialState={...Parent.empty, title: "way too long"},
      ~schema=twoRules,
    )
    let result = ref([])
    await act(() => result := form().validateFields([Field(Title)]))
    expect(result.contents)->toEqual([Error("too long")])
    expect(form().getFieldError(Title))->toEqual(Some("too long"))
  })

  knownDefect("validateFields finds a valid field again after a refused submit", async () => {
    let form = await mountParent(~initialState={...Parent.empty, title: "abc"}, ~schema=twoRules)
    await act(() => form().submit())
    let count = ref(-1)
    await act(() => count := form().validateFields([Field(Title)])->Array.length)
    expect(count.contents > 0)->toEqual(true)
  })

  knownDefect("OnChange keeps the errors of two fields cleared together", async () => {
    let form = await mountParent(
      ~initialState={...Parent.empty, title: "abc", subtitle: "S"},
      ~schema=twoRules,
      ~validationStrategy=OnChange,
    )
    await act(
      () => {
        let {handleChange} = form()
        handleChange(Title, "")
        handleChange(Subtitle, "")
      },
    )
    expect((form().getFieldError(Title), form().getFieldError(Subtitle)))->toEqual((
      Some("too short"),
      Some("subtitle required"),
    ))
  })

  knownDefect("NestedErrors blocks the submit", async () => {
    let sent = ref(0)
    let schema = Parent.Validation.custom(
      _ => NestedErrors([{error: "invalid item", index: 0, name: "name"}]),
      Items,
    )
    let form = await mountParent(
      ~initialState=valid,
      ~schema,
      ~onSubmit=_ => sent := sent.contents + 1,
    )
    await act(() => form().submit())
    expect(sent.contents)->toEqual(0)
  })
})

describe("ReForm: nesting", () => {
  let withChild = {...valid, child: Some(Child.empty)}

  test("a nested change reaches the root", async () => {
    let (parent, child) = await mountWithChild(~initialState=withChild)
    await act(() => child().handleChange(Name, "Oda"))
    expect(parent().values.child)->toEqual(Some(named("Oda")))
    expect(parent().isDirty)->toEqual(true)
  })

  test("an invalid child blocks the submit and shows its error", async () => {
    let sent = ref(0)
    let (parent, child) = await mountWithChild(
      ~initialState=withChild,
      ~onSubmit=_ => sent := sent.contents + 1,
    )
    await act(() => parent().submit())
    expect(sent.contents)->toEqual(0)
    expect(child().getFieldError(Name))->toEqual(Some("name required"))
    await act(() => child().handleChange(Name, "Oda"))
    await act(() => parent().submit())
    expect(sent.contents)->toEqual(1)
  })

  test("an invalid list item blocks the submit", async () => {
    let sent = ref(0)
    let form = await mountParent(
      ~initialState={...valid, items: [named("a"), Child.empty]},
      ~onSubmit=_ => sent := sent.contents + 1,
    )
    await act(() => form().submit())
    expect(sent.contents)->toEqual(0)
  })

  test("two list items changed together are both kept", async () => {
    let probes = [ChildProbe.make(), ChildProbe.make()]
    let parent = await mountParent(
      ~initialState={...valid, items: [Child.empty, Child.empty]},
      ~children=<Parent.NestedItems>
        {(~index) => <ChildProbe.Capture probe={probes->Array.getUnsafe(index)} />}
      </Parent.NestedItems>,
    )
    await act(
      () =>
        probes->Array.forEachWithIndex(
          (probe, index) => ChildProbe.get(probe).handleChange(Name, index->Int.toString),
        ),
    )
    expect(parent().values.items->Array.map(i => i.name))->toEqual(["0", "1"])
  })

  knownDefect("two nested writes in the same event are both kept", async () => {
    let (parent, child) = await mountWithChild(~initialState=withChild)
    await act(
      () => {
        let {handleChange} = child()
        handleChange(Name, "Oda")
        handleChange(Note, "author")
      },
    )
    expect(parent().values.child)->toEqual(Some({...named("Oda"), note: "author"}))
  })

  knownDefect("two nested additions in the same event are both kept", async () => {
    let (parent, child) = await mountWithChild(~initialState=withChild)
    await act(
      () => {
        let {arrayPush} = child()
        arrayPush(Tags, "a")
        arrayPush(Tags, "b")
      },
    )
    expect(parent().values.child->Option.map(c => c.tags))->toEqual(Some(["a", "b"]))
  })

  knownDefect("a corrected nested error is gone once sent again", async () => {
    let (parent, child) = await mountWithChild(~initialState={...withChild, title: ""})
    await act(() => parent().submit())
    await act(() => child().handleChange(Name, "Oda"))
    await act(() => parent().submit())
    expect(child().getFieldError(Name))->toEqual(None)
  })

  knownDefect("resetForm at the root clears nested errors", async () => {
    let (parent, child) = await mountWithChild(~initialState=withChild)
    await act(() => parent().submit())
    await act(() => parent().resetForm())
    expect(child().getFieldError(Name))->toEqual(None)
  })

  knownDefect("an item added after a refused submit does not start with an error", async () => {
    let probe = ChildProbe.make()
    let parent = await mountParent(
      ~initialState=Parent.empty,
      ~children=<Parent.NestedItems>
        {(~index as _) => <ChildProbe.Capture probe />}
      </Parent.NestedItems>,
    )
    await act(() => parent().submit())
    await act(() => parent().arrayPush(Items, Child.empty))
    expect(ChildProbe.get(probe).getFieldError(Name))->toEqual(None)
  })

  describe("the same nested form mounted twice", () => {
    let mountTwice = async () => {
      let (a, b) = (ChildProbe.make(), ChildProbe.make())
      let _ = await mountParent(
        ~initialState=withChild,
        ~children=<>
          <Parent.NestedChild>
            <ChildProbe.Capture probe=a />
          </Parent.NestedChild>
          <Parent.NestedChild>
            <ChildProbe.Capture probe=b />
          </Parent.NestedChild>
        </>,
      )
      (() => ChildProbe.get(a), () => ChildProbe.get(b))
    }

    test(
      "shares its values",
      async () => {
        let (a, b) = await mountTwice()
        await act(() => a().handleChange(Name, "Oda"))
        expect(b().values.name)->toEqual("Oda")
      },
    )

    knownDefect(
      "shares its errors",
      async () => {
        let (a, b) = await mountTwice()
        await act(() => a().validateField(Name))
        expect(b().getFieldError(Name))->toEqual(Some("name required"))
      },
    )
  })

  knownDefect("removing an item does not shift the local state of the next ones", async () => {
    module Local = {
      @react.component
      let make = () => {
        let {values} = Child.useFormExn()
        let (initialName, _) = React.useState(() => values.name)
        <i> {`${values.name}/${initialName}`->React.string} </i>
      }
    }
    let probe = ParentProbe.make()
    let container = await mount(
      <Parent.Root initialState={{...valid, items: ["a", "b", "c"]->Array.map(named)}}>
        <ParentProbe.Capture probe />
        <Parent.NestedItems> {(~index as _) => <Local />} </Parent.NestedItems>
      </Parent.Root>,
    )
    await act(() => ParentProbe.get(probe).arrayRemoveByIndex(Items, 0))
    expect(container->Dom.all("i")->Array.map(Dom.textContent))->toEqual(["b/b", "c/c"])
  })
})
