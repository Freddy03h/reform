// A rule turns the input into a usable value, or explains why it cannot.
// It is a plain function: writing a new one requires nothing from ReForm.

// Path of a nested value, relative to the value the rule receives
type segment =
  | Name(string)
  | Index(int)

type issue = {
  path: array<segment>,
  message: string,
}

type t<'input, 'output> = 'input => result<'output, array<issue>>

let error = message => Error([{path: [], message}])

let under = (issues, segments) =>
  issues->Array.map(issue => {...issue, path: segments->Array.concat(issue.path)})

let ensure = (predicate, message): t<'a, 'a> =>
  value => predicate(value) ? Ok(value) : error(message)

let nonEmpty: t<string, string> = value =>
  value == "" ? error("String must not be empty") : Ok(value)

let float: t<string, float> = value =>
  switch value->String.trim {
  | "" => error("Must be a number")
  | value =>
    switch value->Float.fromString {
    | Some(number) if number->Float.isFinite => Ok(number)
    | Some(_) | None => error("Must be a number")
    }
  }

// `Int.fromString` would accept "12abc" and "1,5"
let int: t<string, int> = value =>
  switch float(value) {
  | Ok(number) if number->Float.toInt->Int.toFloat == number => Ok(number->Float.toInt)
  | Ok(_) | Error(_) => error("Must be a whole number")
  }

let andThen = (first: t<'a, 'b>, next: t<'b, 'c>): t<'a, 'c> =>
  value => first(value)->Result.flatMap(next)

let withError = (rule: t<'a, 'b>, message): t<'a, 'b> =>
  value =>
    switch rule(value) {
    | Ok(_) as valid => valid
    | Error(_) => error(message)
    }

// A string left blank is `None`, otherwise the rule applies
let blank = (rule: t<string, 'b>): t<string, option<'b>> =>
  value => value->String.trim == "" ? Ok(None) : rule(value)->Result.map(value => Some(value))

let optional = (rule: t<'a, 'b>): t<option<'a>, option<'b>> =>
  value =>
    switch value {
    | None => Ok(None)
    | Some(value) => rule(value)->Result.map(value => Some(value))
    }

let list = (rule: t<'a, 'b>): t<array<'a>, array<'b>> =>
  items => {
    let results = items->Array.map(item => rule(item))
    let issues = results->Array.flatMapWithIndex((result, index) =>
      switch result {
      | Ok(_) => []
      | Error(issues) => issues->under([Index(index)])
      }
    )
    issues->Array.isEmpty
      ? Ok(
          results->Array.filterMap(result =>
            switch result {
            | Ok(value) => Some(value)
            | Error(_) => None
            }
          ),
        )
      : Error(issues)
  }
