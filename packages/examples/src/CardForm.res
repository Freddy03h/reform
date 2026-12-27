module Lenses = %lenses(
  type state = {
    number: string,
    expiry: string,
  }
)

include Lenses
include ReForm.Make(Lenses)

let empty = {number: "", expiry: ""}

let digits = number => number->String.replaceRegExp(/\D/g, "")

let parse = rules(_ => [
  On(Number, Rule.ensure(number => number->digits->String.length == 16, "16 digits expected")),
  On(Expiry, Rule.ensure(expiry => /^\d\d\/\d\d$/->RegExp.test(expiry), "MM/YY expected")),
])
