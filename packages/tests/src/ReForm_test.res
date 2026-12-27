open Vitest
open TestUtils
open TestForms

module Rule = ReForm.Rule
module ParentProbe = Probe(Parent)
module ChildProbe = Probe(Child)

afterEach(cleanup)

let valid: Parent.state = {...Parent.empty, title: "Title"}
let named = (name): Child.state => {...Child.empty, name}

let mountParent = async (
  ~initialState,
  ~parse=?,
  ~onSubmit=?,
  ~sideEffect=?,
  ~onSubmitFail=?,
  ~validationStrategy=?,
  ~children=React.null,
) => {
  let probe = ParentProbe.make()
  let _ = await mount(
    <Parent.Root initialState ?parse ?onSubmit ?sideEffect ?onSubmitFail ?validationStrategy>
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

let isSubmitting = (form: Parent.api) => form.formState == Submitting

describe("ReForm: submit", () => {
  test("a valid form is sent once, with its values", async () => {
    let sent = ref([])
    let form = await mountParent(
      ~initialState=valid,
      ~onSubmit=async values => {
        sent := sent.contents->Array.concat([values])
        Ok()
      },
    )
    await act(() => form().submit())
    expect(sent.contents)->toEqual([valid])
  })

  // Refuses the whole form, and no field
  let differ =
    Parent.parse->Rule.andThen(
      Rule.ensure(({title, subtitle}: Parent.state) => title != subtitle, "Write another subtitle"),
    )
  let repeated: Parent.state = {...valid, subtitle: valid.title}

  test("onSubmitFail finds the error of the whole form in the status", async () => {
    let messages = []
    let tell = ({errors, formState}: Parent.api) =>
      switch (formState, errors[0]) {
      | (SubmitFailed(Some(message)), _) | (_, Some({message})) => messages->Array.push(message)
      | _ => ()
      }
    let form = await mountParent(~initialState=repeated, ~parse=differ, ~onSubmitFail=tell)
    await act(() => form().submit())
    expect(form().errors)->toEqual([])
    await act(() => form().handleChange(Title, ""))
    await act(() => form().submit())
    expect(messages)->toEqual(["Write another subtitle", "title required"])
  })

  test("asking before sending: only when nothing is wrong", async () => {
    let (questions, sent) = (ref(0), ref(0))
    let form = await mountParent(
      ~initialState=repeated,
      ~parse=differ,
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        Ok()
      },
    )
    let confirm = (~onConfirm) => {
      questions := questions.contents + 1
      onConfirm()
    }
    let askThenSubmit = () =>
      form().validateExcept([]) ? confirm(~onConfirm=form().submit) : form().submit()

    await act(askThenSubmit)
    expect((questions.contents, sent.contents))->toEqual((0, 0))
    expect(form().formState)->toEqual(SubmitFailed(Some("Write another subtitle")))
    await act(() => form().handleChange(Subtitle, "Other"))
    await act(askThenSubmit)
    expect((questions.contents, sent.contents))->toEqual((1, 1))
    expect(form().formState)->toEqual(Valid)
  })

  test("an invalid form is not sent and reports the failure", async () => {
    let (sent, failed) = (ref(0), ref(0))
    let form = await mountParent(
      ~initialState=Parent.empty,
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        Ok()
      },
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
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        Ok()
      },
    )
    await act(() => form().submit())
    await act(() => form().handleChange(Title, "Title"))
    await act(() => form().submit())
    expect(form().getFieldError(Title))->toEqual(None)
    expect(sent.contents)->toEqual(1)
  })

  // Fake server: answers when the test decides
  let mountWithServer = async () => {
    let (sent, answer) = (ref([]), ref(_ => ()))
    let form = await mountParent(~initialState=valid, ~onSubmit=({title}) => {
      sent := sent.contents->Array.concat([title])
      Promise.make((resolve, _) => answer := resolve)
    })
    (form, sent, result => act(() => answer.contents(result)))
  }

  test("submitting waits for the answer and ignores further submits", async () => {
    let (form, sent, answer) = await mountWithServer()
    await act(() => form().handleChange(Title, "A"))
    await act(
      () => {
        form().submit()
        form().submit()
      },
    )
    await act(() => form().submit())
    expect((isSubmitting(form()), sent.contents))->toEqual((true, ["A"]))
    await answer(Ok())
    expect((isSubmitting(form()), form().formState, form().isDirty))->toEqual((false, Valid, false))
    await act(() => form().submit())
    expect(sent.contents)->toEqual(["A", "A"])
  })

  test("a server refusal keeps the input and allows sending again", async () => {
    let (form, sent, answer) = await mountWithServer()
    await act(() => form().handleChange(Title, "A"))
    await act(() => form().submit())
    await answer(Rule.error("422"))
    expect((form().formState, form().isDirty, form().values.title))->toEqual((
      SubmitFailed(Some("422")),
      true,
      "A",
    ))
    await act(() => form().submit())
    expect(sent.contents->Array.length)->toEqual(2)
  })

  test("a change made while sending is still to be saved", async () => {
    let (form, _, answer) = await mountWithServer()
    await act(() => form().submit())
    await act(() => form().handleChange(Title, "B"))
    expect(isSubmitting(form()))->toEqual(true)
    await answer(Ok())
    expect((form().formState, form().isDirty))->toEqual((Dirty, true))
  })

  test("an answer that arrives after a reset is ignored", async () => {
    let (form, _, answer) = await mountWithServer()
    await act(() => form().submit())
    await act(() => form().resetForm())
    await answer(Rule.error("too late"))
    expect(form().formState)->toEqual(Pristine)
  })
})

describe("ReForm: submitting is a side effect", () => {
  // Keeps the submission, for the test to answer
  let mountPending = async (~cancel=?) => {
    let last: ref<option<Parent.submission<Parent.state>>> = ref(None)
    let sent = ref(0)
    let form = await mountParent(~initialState=valid, ~sideEffect=submission => {
      last := Some(submission)
      sent := sent.contents + 1
      cancel
    })
    await act(() => form().submit())
    (form, last.contents->Option.getOrThrow, sent)
  }

  test("the form waits for an action", async () => {
    let (form, {output, send}: Parent.submission<Parent.state>, sent) = await mountPending()
    expect(output)->toEqual(valid)
    expect(form().formState)->toEqual(Submitting)
    await act(() => form().submit())
    expect(sent.contents)->toEqual(1)
    await act(() => send(Saved))
    expect(form().formState)->toEqual(Valid)
  })

  test("only the first answer counts", async () => {
    let (form, {send}: Parent.submission<Parent.state>, _) = await mountPending()
    await act(() => send(Refused([Parent.issue(Title, "Already used")])))
    await act(() => send(Saved))
    expect(form().formState)->toEqual(Errored)
    expect(form().getFieldError(Title))->toEqual(Some("Already used"))
  })

  test("the whole form can fail, with a message", async () => {
    let (form, {send}: Parent.submission<Parent.state>, _) = await mountPending()
    await act(() => send(Failed("Closed on Sundays")))
    expect(form().formState)->toEqual(SubmitFailed(Some("Closed on Sundays")))
  })

  test("the form can start again right after the answer", async () => {
    let (form, submission, _) = await mountPending()
    await act(
      () => {
        submission.send(Saved)
        submission.form.resetForm(~values=Parent.empty)
      },
    )
    expect(form().values)->toEqual(Parent.empty)
    expect((form().formState, form().isDirty))->toEqual((Pristine, false))
    expect(form().getFieldError(Title))->toEqual(None)
  })

  test("an answer given at once works too", async () => {
    let form = await mountParent(
      ~initialState=valid,
      ~sideEffect=({send}) => {
        send(Saved)
        None
      },
    )
    await act(() => form().submit())
    expect(form().formState)->toEqual(Valid)
  })

  test("resetForm cancels, once, and the late answer is ignored", async () => {
    let cancelled = ref(0)
    let (form, {send}: Parent.submission<Parent.state>, _) = await mountPending(
      ~cancel=() => cancelled := cancelled.contents + 1,
    )
    await act(() => form().resetForm())
    await act(() => form().resetForm())
    await act(() => send(Refused([])))
    expect((cancelled.contents, form().formState))->toEqual((1, Pristine))
  })

  test("leaving the page cancels, once", async () => {
    let cancelled = ref(0)
    let _ = await mountPending(~cancel=() => cancelled := cancelled.contents + 1)
    await cleanup()
    expect(cancelled.contents)->toEqual(1)
  })

  test("nothing is cancelled after the answer", async () => {
    let cancelled = ref(0)
    let (form, {send}: Parent.submission<Parent.state>, _) = await mountPending(
      ~cancel=() => cancelled := cancelled.contents + 1,
    )
    await act(() => send(Saved))
    await act(() => form().resetForm())
    await cleanup()
    expect(cancelled.contents)->toEqual(0)
  })

  test("an answer to an older submit is ignored", async () => {
    let (form, first, _) = await mountPending()
    await act(() => form().resetForm())
    await act(() => form().submit())
    await act(() => first.send(Refused([])))
    expect(form().formState)->toEqual(Submitting)
  })
})

describe("ReForm: converting one field", () => {
  test("rules checks the others, and every error is reported", async () => {
    let parse = Child.parser(
      (values, {check, rules}) => {
        rules([On(Name, Child.Rule.nonEmpty)])
        check(Note, Child.Rule.int)->Option.map(note => (values, note))
      },
    )
    let valid = {...named("a"), note: "12"}
    expect(parse(valid))->toEqual(Ok((valid, 12)))
    expect(parse({...valid, name: ""}))->toEqual(Error([Child.issue(Name, "Required")]))
    expect(parse({...valid, name: "", note: "x"}))->toEqual(
      Error([Child.issue(Name, "Required"), Child.issue(Note, "Must be a whole number")]),
    )
  })
})

describe("ReForm: errors that no rule can find", () => {
  let mountRefused = async issues => {
    let probe = ChildProbe.make()
    let sent = ref(0)
    let form = await mountParent(
      ~initialState={...valid, child: Some(named("a")), items: [named("b"), named("c")]},
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        sent.contents == 1 ? Error(issues) : Ok()
      },
      ~children=<Parent.NestedItems>
        // Holds the last item
        {(~index as _) => <ChildProbe.Capture probe />}
      </Parent.NestedItems>,
    )
    await act(() => form().submit())
    (form, () => ChildProbe.get(probe), sent)
  }

  test("the server refuses a field: shown on it, until it changes", async () => {
    let (form, _, sent) = await mountRefused([Parent.issue(Title, "Already used")])
    expect(form().getFieldError(Title))->toEqual(Some("Already used"))
    expect((form().formState, form().isDirty))->toEqual((Errored, false))
    await act(() => form().handleChange(Subtitle, "S"))
    expect(form().getFieldError(Title))->toEqual(Some("Already used"))
    await act(() => form().handleChange(Title, "Other"))
    expect(form().getFieldError(Title))->toEqual(None)
    await act(() => form().submit())
    expect((form().formState, sent.contents))->toEqual((Valid, 2))
  })

  test("a refused field never blocks sending again: the server decides", async () => {
    let (form, _, sent) = await mountRefused([Parent.issue(Title, "Already used")])
    await act(() => form().submit())
    expect((form().formState, sent.contents))->toEqual((Valid, 2))
    expect(form().getFieldError(Title))->toEqual(None)
  })

  test("the server refuses a field of an array item: the error follows the item", async () => {
    let (form, item, _) = await mountRefused(
      [Child.issue(Name, "Unknown")]->Rule.under([Name("Items"), Index(1)]),
    )
    expect(item().getFieldError(Name))->toEqual(Some("Unknown"))
    await act(() => form().arrayRemoveByIndex(Items, 0))
    expect(item().getFieldError(Name))->toEqual(Some("Unknown"))
    await act(() => item().handleChange(Name, "d"))
    expect(item().getFieldError(Name))->toEqual(None)
  })

  test("a field and the whole form can be refused together", async () => {
    let (form, _, _) = await mountRefused([
      {path: [], message: "Order refused"},
      Parent.issue(Title, "Already used"),
    ])
    expect(form().formState)->toEqual(SubmitFailed(Some("Order refused")))
    expect(form().getFieldError(Title))->toEqual(Some("Already used"))
  })

  test("addErrors shows an error at once, also from a nested form", async () => {
    let (parent, child) = await mountWithChild(~initialState={...valid, child: Some(named("a"))})
    await act(() => child().addErrors([Child.issue(Name, "Taken")]))
    expect(child().getFieldError(Name))->toEqual(Some("Taken"))
    expect(parent().validateExcept([]))->toEqual(false)
    await act(() => child().handleChange(Name, "b"))
    expect(child().getFieldError(Name))->toEqual(None)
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
    expect((form().formState, form().isDirty))->toEqual((Pristine, false))
    expect(form().getFieldError(Title))->toEqual(None)
  })

  test("the form is no longer dirty once its original values are back", async () => {
    let form = await mountParent(~initialState={...valid, items: [named("a")]})
    await act(() => form().handleChange(Title, "Draft"))
    await act(() => form().arrayPush(Items, named("b")))
    expect((form().formState, form().isDirty))->toEqual((Dirty, true))
    await act(() => form().arrayRemoveByIndex(Items, 1))
    await act(() => form().handleChange(Title, "Title"))
    expect((form().formState, form().isDirty))->toEqual((Pristine, false))
  })

  test("the form is no longer Errored once everything is fixed", async () => {
    let form = await mountParent(~initialState=Parent.empty)
    await act(() => form().submit())
    await act(() => form().handleChange(Title, "T"))
    expect(form().formState)->toEqual(Dirty)
  })

  test("resetForm with values makes them the saved ones", async () => {
    let form = await mountParent(~initialState=Parent.empty)
    await act(() => form().submit())
    await act(() => form().resetForm(~values=valid))
    expect((form().values, form().isDirty))->toEqual((valid, false))
    await act(() => form().handleChange(Title, "Draft"))
    await act(() => form().resetForm())
    expect(form().values)->toEqual(valid)
  })

  test("adding to an array makes the form dirty", async () => {
    let form = await mountParent(~initialState=valid)
    await act(() => form().arrayPush(Items, named("a")))
    expect(form().isDirty)->toEqual(true)
  })

  test("isDirty stays true after a submit refused by validation", async () => {
    let form = await mountParent(~initialState=Parent.empty)
    await act(() => form().submit())
    expect(form().isDirty)->toEqual(false)
    await act(() => form().handleChange(Subtitle, "S"))
    expect((form().formState, form().isDirty))->toEqual((Errored, true))
  })

  test("removing one of several identical items removes the right one", async () => {
    let created = ref(0)
    module Local = {
      @react.component
      let make = () => {
        let (id, _) = React.useState(
          () => {
            created := created.contents + 1
            created.contents
          },
        )
        <i> {id->React.int} </i>
      }
    }
    let probe = ParentProbe.make()
    let container = await mount(
      <Parent.Root initialState={{...valid, items: [Child.empty, Child.empty]}}>
        <ParentProbe.Capture probe />
        <Parent.NestedItems> {(~index as _) => <Local />} </Parent.NestedItems>
      </Parent.Root>,
    )
    let ids = () => container->Dom.all("i")->Array.map(Dom.textContent)
    await act(() => ParentProbe.get(probe).arrayRemoveByIndex(Items, 0))
    expect(ids())->toEqual(["2"])
    await act(() => ParentProbe.get(probe).arrayPush(Items, Child.empty))
    expect(ids())->toEqual(["2", "3"])
  })

  test("resetForm after a save goes back to the saved values", async () => {
    let form = await mountParent(~initialState=valid)
    await act(() => form().handleChange(Title, "Saved"))
    await act(() => form().submit())
    await act(() => form().handleChange(Title, "Draft"))
    await act(() => form().resetForm())
    expect(form().values.title)->toEqual("Saved")
    expect((form().formState, form().isDirty))->toEqual((Pristine, false))
  })
})

describe("ReForm: validation", () => {
  let twoRules = Parent.parser((values, {check}) => {
    let title =
      Rule.ensure(title => title->String.length >= 2, "too short")->Rule.andThen(
        Rule.ensure(title => title->String.length <= 3, "too long"),
      )
    switch (
      check(Title, title),
      check(Subtitle, Rule.nonEmpty->Rule.withError("subtitle required")),
    ) {
    | (Some(_), Some(_)) => Some(values)
    | _ => None
    }
  })

  test("validateField applies every rule of the field", async () => {
    let form = await mountParent(
      ~initialState={...Parent.empty, title: "way too long"},
      ~parse=twoRules,
    )
    await act(() => form().validateField(Title))
    expect(form().getFieldError(Title))->toEqual(Some("too long"))
  })

  // The subtitle must repeat the title
  let linked = Parent.parser((values, {check}) =>
    check(Subtitle, Rule.ensure(subtitle => subtitle == values.title, "not the title"))->Option.map(
      _ => values,
    )
  )

  [ReForm.OnDemand, OnChange]->Array.forEach(validationStrategy =>
    test(
      `the error of a linked field goes away by fixing the other one (${validationStrategy ==
          OnChange
          ? "OnChange"
          : "OnDemand"})`,
      async () => {
        let form = await mountParent(
          ~initialState={...Parent.empty, title: "a", subtitle: "b"},
          ~parse=linked,
          ~validationStrategy,
        )
        await act(() => form().submit())
        expect(form().getFieldError(Subtitle))->toEqual(Some("not the title"))
        await act(() => form().handleChange(Title, "b"))
        expect(form().getFieldError(Subtitle))->toEqual(None)
      },
    )
  )

  test("each item of a list of strings has its own error", async () => {
    let probe = ChildProbe.make()
    module Root = {
      @react.component
      let make = () => {
        let form = Child.useForm(
          ~initialState={...named("a"), tags: ["", "ok", ""]},
          ~parse=Child.parser(
            (values, {check}) =>
              check(Tags, Rule.array(Rule.nonEmpty->Rule.withError("empty")))->Option.map(
                _ => values,
              ),
          ),
          ~onSubmit=Child.promise(async _ => Ok()),
        )
        <Child.Provider value=form>
          <ChildProbe.Capture probe />
        </Child.Provider>
      }
    }
    let _ = await mount(<Root />)
    let form = () => ChildProbe.get(probe)
    let errors = () =>
      [Child.TagsAt(0), TagsAt(1), TagsAt(2)]->Array.map(tag => form().getFieldError(tag))
    await act(() => form().submit())
    expect(errors())->toEqual([Some("empty"), None, Some("empty")])
    await act(() => form().handleChange(TagsAtExn(0), "a"))
    expect(errors())->toEqual([None, None, Some("empty")])
    await act(() => form().arrayRemoveByIndex(Tags, 0))
    expect(errors())->toEqual([None, Some("empty"), None])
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

  test("validateFields applies every rule of the field", async () => {
    let form = await mountParent(
      ~initialState={...Parent.empty, title: "way too long"},
      ~parse=twoRules,
    )
    let result = ref(true)
    await act(() => result := form().validateFields([Field(Title)]))
    expect(result.contents)->toEqual(false)
    expect(form().getFieldError(Title))->toEqual(Some("too long"))
  })

  test("validateFields finds a valid field again after a refused submit", async () => {
    let form = await mountParent(~initialState={...Parent.empty, title: "abc"}, ~parse=twoRules)
    await act(() => form().submit())
    let isValid = ref(false)
    await act(() => isValid := form().validateFields([Field(Title)]))
    expect(isValid.contents)->toEqual(true)
  })

  test("OnChange keeps the errors of two fields cleared together", async () => {
    let form = await mountParent(
      ~initialState={...Parent.empty, title: "abc", subtitle: "S"},
      ~parse=twoRules,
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

  test("an error without a field is shown as a submit failure", async () => {
    let sent = ref(0)
    let form = await mountParent(
      ~initialState=valid,
      ~parse=_ => Rule.error("duplicate"),
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        Ok()
      },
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
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        Ok()
      },
    )
    await act(() => parent().submit())
    expect(sent.contents)->toEqual(0)
    expect(child().getFieldError(Name))->toEqual(Some("name required"))
    await act(() => child().handleChange(Name, "Oda"))
    await act(() => parent().submit())
    expect(sent.contents)->toEqual(1)
  })

  test("an invalid array item blocks the submit", async () => {
    let sent = ref(0)
    let form = await mountParent(
      ~initialState={...valid, items: [named("a"), Child.empty]},
      ~onSubmit=async _ => {
        sent := sent.contents + 1
        Ok()
      },
    )
    await act(() => form().submit())
    expect(sent.contents)->toEqual(0)
  })

  test("two array items changed together are both kept", async () => {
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

  test("two nested writes in the same event are both kept", async () => {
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

  test("two nested additions in the same event are both kept", async () => {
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

  test("a corrected nested error is gone once sent again", async () => {
    let (parent, child) = await mountWithChild(~initialState={...withChild, title: ""})
    await act(() => parent().submit())
    await act(() => child().handleChange(Name, "Oda"))
    await act(() => parent().submit())
    expect(child().getFieldError(Name))->toEqual(None)
  })

  test("resetForm at the root clears nested errors", async () => {
    let (parent, child) = await mountWithChild(~initialState=withChild)
    await act(() => parent().submit())
    await act(() => parent().resetForm())
    expect(child().getFieldError(Name))->toEqual(None)
  })

  test("an item added after a refused submit does not start with an error", async () => {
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

  test("after a refused submit, the error follows the input", async () => {
    let (parent, child) = await mountWithChild(~initialState={...withChild, title: ""})
    await act(() => parent().submit())
    await act(() => child().handleChange(Name, "Oda"))
    expect(child().getFieldError(Name))->toEqual(None)
    expect(parent().getFieldError(Title))->toEqual(Some("title required"))
    await act(() => child().handleChange(Name, ""))
    expect(child().getFieldError(Name))->toEqual(Some("name required"))
  })

  test("an error follows its item when another one is removed", async () => {
    let probe = ChildProbe.make()
    let parent = await mountParent(
      ~initialState={...valid, items: [named("a"), named("b"), Child.empty]},
      ~children=<Parent.NestedItems>
        {(~index as _) => <ChildProbe.Capture probe />}
      </Parent.NestedItems>,
    )
    await act(() => parent().submit())
    expect(ChildProbe.get(probe).getFieldError(Name))->toEqual(Some("name required"))
    await act(() => parent().arrayRemoveByIndex(Items, 0))
    expect(ChildProbe.get(probe).values)->toEqual(Child.empty)
    expect(ChildProbe.get(probe).getFieldError(Name))->toEqual(Some("name required"))
    await act(() => parent().arrayRemoveByIndex(Items, 1))
    expect(parent().validateExcept([]))->toEqual(true)
  })

  test("replacing a value forgets the errors of its old content", async () => {
    let (parent, child) = await mountWithChild(~initialState=withChild)
    await act(() => parent().submit())
    await act(() => parent().handleChange(Child, Some(Child.empty)))
    expect(child().getFieldError(Name))->toEqual(None)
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

    test(
      "shares its errors",
      async () => {
        let (a, b) = await mountTwice()
        await act(() => a().validateField(Name))
        expect(b().getFieldError(Name))->toEqual(Some("name required"))
      },
    )
  })

  test("removing an item does not shift the local state of the next ones", async () => {
    module Local = {
      @react.component
      let make = () => {
        let name = Child.useFormExn().values.name
        let (initialName, _) = React.useState(() => name)
        <i> {`${name}/${initialName}`->React.string} </i>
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

@module("react-dom/server") external renderToString: React.element => string = "renderToString"

describe("ReForm: names and errors of the fields", () => {
  test("a name is unique, and stays the same when an array changes", async () => {
    module Name = {
      @react.component
      let make = () => <i> {Child.useField(Name).name->React.string} </i>
    }
    let probe = ParentProbe.make()
    let container = await mount(
      <Parent.Root
        initialState={{...valid, child: Some(Child.empty), items: [named("a"), named("b")]}}
      >
        <ParentProbe.Capture probe />
        <Parent.NestedChild>
          <Name />
        </Parent.NestedChild>
        <Parent.NestedItems> {(~index as _) => <Name />} </Parent.NestedItems>
      </Parent.Root>,
    )
    let names = () => container->Dom.all("i")->Array.map(Dom.textContent)
    expect(names())->toEqual(["Child.Name", "Items.0.Name", "Items.1.Name"])
    await act(() => ParentProbe.get(probe).arrayRemoveByIndex(Items, 0))
    expect(names())->toEqual(["Child.Name", "Items.1.Name"])
  })

  test("a list of strings keeps the local state of its inputs", async () => {
    let probe = ChildProbe.make()
    module Tag = {
      @react.component
      let make = (~index) => {
        let {value, name} = Child.useField(TagsAtExn(index))
        let (initial, _) = React.useState(() => value)
        <i> {`${name} ${value}/${initial}`->React.string} </i>
      }
    }
    module Tags = {
      @react.component
      let make = () =>
        Child.useItemKeys(Tags)
        ->Array.mapWithIndex((key, index) => <Tag key index />)
        ->React.array
    }
    module Root = {
      @react.component
      let make = () => {
        let form = Child.useForm(
          ~initialState={...named("a"), tags: ["x", "y", "y"]},
          ~parse=Child.parse,
          ~onSubmit=Child.promise(async _ => Ok()),
        )
        <Child.Provider value=form>
          <ChildProbe.Capture probe />
          <Tags />
        </Child.Provider>
      }
    }
    let container = await mount(<Root />)
    let tags = () => container->Dom.all("i")->Array.map(Dom.textContent)
    expect(tags())->toEqual(["Tags.0 x/x", "Tags.1 y/y", "Tags.2 y/y"])
    await act(() => ChildProbe.get(probe).arrayRemoveByIndex(Tags, 0))
    expect(tags())->toEqual(["Tags.1 y/y", "Tags.2 y/y"])
    await act(() => ChildProbe.get(probe).handleChange(TagsAtExn(1), "z"))
    expect(tags())->toEqual(["Tags.1 y/y", "Tags.2 z/y"])
  })

  test("useErrors lists what is visible, in the order of the rules", async () => {
    module Summary = {
      @react.component
      let make = () =>
        ReForm.useErrors()
        ->Array.map(({name, message}) => <i key=name> {`${name}: ${message}`->React.string} </i>)
        ->React.array
    }
    let probe = ParentProbe.make()
    let container = await mount(
      <Parent.Root initialState={{...Parent.empty, items: [named("a"), Child.empty]}}>
        <ParentProbe.Capture probe />
        <Summary />
      </Parent.Root>,
    )
    let summary = () => container->Dom.all("i")->Array.map(Dom.textContent)
    expect(summary())->toEqual([])
    await act(() => ParentProbe.get(probe).submit())
    expect(summary())->toEqual(["Title: title required", "Items.1.Name: name required"])
    await act(() => ParentProbe.get(probe).handleChange(Title, "T"))
    expect(summary())->toEqual(["Items.1.Name: name required"])
    expect(ParentProbe.get(probe).errors->Array.map(({name}) => name))->toEqual(["Items.1.Name"])
  })
})

describe("ReForm: rendering", () => {
  test("a field outside of its form says so", async () => {
    let message = try renderToString(<Parent.Field field=Title render={_ => React.null} />) catch {
    | JsExn(error) => error->JsExn.message->Option.getOr("")
    }
    expect(message->String.includes("must be rendered inside the Provider"))->toEqual(true)
  })

  test("a form can be rendered on the server", async () => {
    let html = renderToString(
      <Parent.Root initialState=valid>
        <Parent.Field field=Title render={({value}) => value->React.string} />
      </Parent.Root>,
    )
    expect(html)->toEqual("Title")
  })

  // Which `count(name)` were called by `callback`
  let makeCounter = () => {
    let renders = dict{}
    let count = name => renders->Dict.set(name, renders->Dict.get(name)->Option.getOr(0) + 1)
    let drawnBy = async callback => {
      renders->Dict.keysToArray->Array.forEach(name => renders->Dict.delete(name))
      await act(callback)
      renders->Dict.toArray
    }
    (count, drawnBy)
  }

  test("a change only renders its own field", async () => {
    let (count, drawnBy) = makeCounter()
    let show = name =>
      ({value}: ReForm.fieldInterface<string>) => {
        count(name)
        value->React.string
      }
    module Status = {
      @react.component
      let make = () => {
        let {isDirty} = ReForm.useStatus()
        let errors = ReForm.useErrors()
        count("status")
        <b> {`${isDirty ? "dirty" : ""} ${errors->Array.length->Int.toString}`->React.string} </b>
      }
    }
    let form = await mountParent(
      ~initialState={
        ...valid,
        child: Some(Child.empty),
        items: ["a", "b", "c"]->Array.map(named),
      },
      ~children=<>
        <Status />
        <Parent.Field field=Title render={show("title")} />
        <Parent.Field field=Subtitle render={show("subtitle")} />
        <Parent.NestedChild>
          <Child.Field field=Name render={show("child")} />
        </Parent.NestedChild>
        <Parent.NestedItems>
          {(~index) => {
            count(`item ${index->Int.toString}`)
            <Child.Field field=Name render={show(`name ${index->Int.toString}`)} />
          }}
        </Parent.NestedItems>
      </>,
    )
    let items = () => form().values.items
    expect(await drawnBy(() => form().handleChange(Title, "T")))->toEqual([
      ("status", 1),
      ("title", 1),
    ])
    expect(await drawnBy(() => form().handleChange(Title, "Ti")))->toEqual([("title", 1)])
    expect(await drawnBy(() => form().handleChange(Child, Some(named("Oda")))))->toEqual([
      ("child", 1),
    ])
    expect(
      await drawnBy(() => form().arrayUpdateByIndex(~field=Items, ~index=1, named("B"))),
    )->toEqual([("name 1", 1)])
    expect(await drawnBy(() => form().arrayPush(Items, named("d"))))->toEqual([
      ("item 3", 1),
      ("name 3", 1),
    ])
    expect(items()->Array.map(({name}) => name))->toEqual(["a", "B", "c", "d"])
  })

  test("the component that calls useForm reads the values", async () => {
    module Page = {
      @react.component
      let make = () => {
        let form = Child.useForm(
          ~initialState=named("a"),
          ~parse=Child.parse,
          ~onSubmit=Child.promise(async _ => Ok()),
        )
        <Child.Provider value=form>
          <button onClick={_ => form.handleChange(Name, form.values.name ++ "!")}>
            {`${form.values.name} ${form.isDirty ? "dirty" : "saved"}`->React.string}
          </button>
        </Child.Provider>
      }
    }
    let container = await mount(<Page />)
    let button = container->Dom.get("button")
    expect(button->Dom.textContent)->toEqual("a saved")
    await act(() => button->Dom.click)
    await act(() => button->Dom.click)
    expect(button->Dom.textContent)->toEqual("a!! dirty")
  })

  test("an input wrapped in memo only renders for its own field", async () => {
    let (count, drawnBy) = makeCounter()
    module Input = {
      @react.component
      let make = (~field: ReForm.fieldInterface<string>, ~label) => {
        count(label)
        <input
          value={field.value}
          onChange={event => ReForm.Helpers.handleChange(field.handleChange, event)}
        />
      }

      let make = React.memo(make)
    }
    // Renders at every keystroke, and writes `render` in place
    module Page = {
      @react.component
      let make = () => {
        let form = Child.useForm(
          ~initialState={...named("a"), tags: ["x", "y"]},
          ~parse=Child.parse,
          ~onSubmit=Child.promise(async _ => Ok()),
        )
        <Child.Provider value=form>
          <Child.Field field=Name render={field => <Input field label="name" />} />
          <Child.Field field=Note render={field => <Input field label="note" />} />
          <Child.Field field=TagsAtExn(0) render={field => <Input field label="tag" />} />
        </Child.Provider>
      }
    }
    let container = await mount(<Page />)
    let type_ = (index, value) =>
      drawnBy(() => container->Dom.all("input")->Array.getUnsafe(index)->Dom.setValue(value))
    expect(await type_(0, "b"))->toEqual([("name", 1)])
    expect(await type_(1, "n"))->toEqual([("note", 1)])
    expect(await type_(2, "z"))->toEqual([("tag", 1)])
    expect(container->Dom.all("input")->Array.map(Dom.value))->toEqual(["b", "n", "z"])
  })

  test("works in StrictMode", async () => {
    let (sent, cancelled) = (ref(0), ref(0))
    let probe = ParentProbe.make()
    let _ = await mount(
      <React.StrictMode>
        <Parent.Root
          initialState=valid
          sideEffect={_ => {
            sent := sent.contents + 1
            Some(() => cancelled := cancelled.contents + 1)
          }}
        >
          <ParentProbe.Capture probe />
        </Parent.Root>
      </React.StrictMode>,
    )
    let form = () => ParentProbe.get(probe)
    await act(() => form().arrayPush(Items, named("a")))
    expect(form().values.items->Array.length)->toEqual(1)
    await act(() => form().submit())
    expect((sent.contents, cancelled.contents, isSubmitting(form())))->toEqual((1, 0, true))
    await cleanup()
    expect((sent.contents, cancelled.contents))->toEqual((1, 1))
  })

  test("a removed nested form goes away without an error", async () => {
    module Name = {
      @react.component
      let make = () => <i> {Child.useField(Name).value->React.string} </i>
    }
    let probe = ParentProbe.make()
    let container = await mount(
      <Parent.Root
        initialState={{...valid, child: Some(named("a")), items: [named("b"), named("c")]}}
      >
        <ParentProbe.Capture probe />
        <Parent.NestedChild>
          <Name />
        </Parent.NestedChild>
        <Parent.NestedItems> {(~index as _) => <Name />} </Parent.NestedItems>
      </Parent.Root>,
    )
    let names = () => container->Dom.all("i")->Array.map(Dom.textContent)
    expect(names())->toEqual(["a", "b", "c"])
    await act(
      () => {
        ParentProbe.get(probe).handleChange(Child, None)
        ParentProbe.get(probe).arrayRemoveByIndex(Items, 0)
      },
    )
    expect(names())->toEqual(["c"])
  })
})
