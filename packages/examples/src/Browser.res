// The few browser functions the examples need
module Storage = {
  @val @scope("localStorage") @return(nullable)
  external get: string => option<string> = "getItem"
  @val @scope("localStorage") external set: (string, string) => unit = "setItem"
  @val @scope("localStorage") external remove: string => unit = "removeItem"
}

type element
@val @scope("document") @return(nullable)
external byId: string => option<element> = "getElementById"
@send external focus: element => unit = "focus"

type event
@val external onWindow: (string, event => unit) => unit = "addEventListener"
@val external offWindow: (string, event => unit) => unit = "removeEventListener"
@send external preventDefault: event => unit = "preventDefault"

module Params = {
  type t
  @new external make: string => t = "URLSearchParams"
  @new external fromDict: dict<string> => t = "URLSearchParams"
  @send @return(nullable) external get: (t, string) => option<string> = "get"
  @send external toString: t => string = "toString"
}

@val @scope("location") external search: string = "search"
@val @scope("location") external pathname: string = "pathname"
@val @scope("history")
external replaceState: (@as(json`null`) _, @as("") _, string) => unit = "replaceState"

module File = {
  type t
  @get external name: t => string = "name"
  @get external size: t => int = "size"
  @get external type_: t => string = "type"
}
