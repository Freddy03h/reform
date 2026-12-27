// The part of https://standardschema.dev that a form needs. Zod, Valibot, Sury, ArkType and others
// follow it, so one adapter is enough and ReForm depends on none of them.

module Rule = ReForm__Rule

// A schema of any of these libraries
type t<'input, 'output>

@unboxed
type key =
  | Text(string)
  | Position(float)

// Both exist: Zod gives the key, Valibot an object that holds it
@unboxed
type segment =
  | Text(string)
  | Position(float)
  | Object({key: key})

type issue = {message: string, path?: array<segment>}

@unboxed
type answer<'output> =
  | Now({value?: 'output, issues?: array<issue>})
  | Later(promise<unknown>)

type props<'input, 'output>
@get external props: t<'input, 'output> => props<'input, 'output> = "~standard"
@send external validate: (props<'input, 'output>, 'input) => answer<'output> = "validate"

// A field has the name of its key with a capital: `price` is `Price`
let toSegment = (key: key): Rule.segment =>
  switch key {
  | Text(text) => Name(text->String.charAt(0)->String.toUpperCase ++ text->String.slice(~start=1))
  | Position(index) => Index(index->Float.toInt)
  }

let toIssue = ({message, ?path}): Rule.issue => {
  message,
  path: path
  ->Option.getOr([])
  ->Array.map(segment =>
    switch segment {
    | Text(text) => toSegment(Text(text))
    | Position(index) => toSegment(Position(index))
    | Object({key}) => toSegment(key)
    }
  )
  // Where ReScript keeps the content of a constructor. For ReForm, `Card({number})` has a number.
  ->Array.filter(segment => segment != Name("_0")),
}

// For the whole form or for one field: the errors go to the fields that the schema names
let rule = (schema: t<'input, 'output>): Rule.t<'input, 'output> =>
  input =>
    switch schema->props->validate(input) {
    | Now({issues}) => Error(issues->Array.map(toIssue))
    // Not `Some(value)`: the output may be `undefined`
    | Now({?value}) => Ok(value->Option.getUnsafe)
    // A rule answers while rendering, it cannot wait
    | Later(_) => Rule.error("This schema is asynchronous, ReForm needs an answer at once")
    }
