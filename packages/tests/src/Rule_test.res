open Vitest

module Rule = ReForm.Rule

let message = result =>
  switch result {
  | Ok(_) => None
  | Error(issues) => issues->Array.get(0)->Option.map(({message}: Rule.issue) => message)
  }

describe("Rule", () => {
  test("nonEmpty, email and required", async () => {
    expect(["", "a"]->Array.map(Rule.nonEmpty))->toEqual([Rule.error("Required"), Ok("a")])
    expect(
      ["ada@example.com", "ada", "ada@example", "a b@example.com"]->Array.map(
        value => Rule.email(value)->Result.isOk,
      ),
    )->toEqual([true, false, false, false])
    expect(Rule.required(None)->message)->toEqual(Some("Required"))
    expect(Rule.required(Some(false)))->toEqual(Ok(false))
  })

  test("float and int refuse what is only partly a number", async () => {
    expect([" 12 ", "1.5", "-3"]->Array.map(Rule.float))->toEqual([Ok(12.), Ok(1.5), Ok(-3.)])
    expect(
      ["", "12abc", "1,5", "Infinity"]->Array.map(value => Rule.float(value)->Result.isOk),
    )->toEqual([false, false, false, false])
    expect(["12", "1.5", "12abc"]->Array.map(value => Rule.int(value)->Result.isOk))->toEqual([
      true,
      false,
      false,
    ])
  })

  test("blank and optional let a missing value through", async () => {
    let quantity = Rule.blank(Rule.int)
    expect((quantity("  "), quantity("3"), quantity("x")->message))->toEqual((
      Ok(None),
      Ok(Some(3)),
      Some("Must be a whole number"),
    ))
    expect((Rule.optional(Rule.int)(None), Rule.optional(Rule.int)(Some("3"))))->toEqual((
      Ok(None),
      Ok(Some(3)),
    ))
  })

  test("andThen stops at the first error, withError replaces it", async () => {
    let adult = Rule.int->Rule.andThen(Rule.ensure(age => age >= 18, "Adults only"))
    expect(["x", "12", "30"]->Array.map(value => adult(value)->message))->toEqual([
      Some("Must be a whole number"),
      Some("Adults only"),
      None,
    ])
    expect((adult->Rule.withError("No"))("12")->message)->toEqual(Some("No"))
  })

  test("array reports every wrong item at its index", async () => {
    expect(Rule.array(Rule.int)(["1", "x", "3", ""]))->toEqual(
      Error([
        {path: [Index(1)], message: "Must be a whole number"},
        {path: [Index(3)], message: "Must be a whole number"},
      ]),
    )
    expect(Rule.array(Rule.int)(["1", "2"]))->toEqual(Ok([1, 2]))
  })
})
