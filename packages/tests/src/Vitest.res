type assertion<'a>

@module("vitest") external describe: (string, unit => unit) => unit = "describe"
@module("vitest") external test: (string, unit => promise<unit>) => unit = "test"

// Known defect: the test describes the wanted behaviour and must fail today.
// Once fixed, Vitest turns it red: change it back to `test`.
@module("vitest") @scope("test")
external knownDefect: (string, unit => promise<unit>) => unit = "fails"

@module("vitest") external afterEach: (unit => promise<unit>) => unit = "afterEach"

@module("vitest") external expect: 'a => assertion<'a> = "expect"
@send external toEqual: (assertion<'a>, 'a) => unit = "toEqual"
@send external toContain: (assertion<string>, string) => unit = "toContain"
