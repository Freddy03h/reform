---
title: Use cases
description: "Complete forms, with their source."
---

Each page is a form you can use, followed by all of its code, in two versions:

- **Plain HTML** repeats the inputs, so that nothing is hidden. It shows what ReForm gives to each of
  them, and that you need no component to begin.
- **With your components** is the same form, with inputs written once in `Fields.res`. This is what a
  real application looks like: usually one line for each field.
  [Reusable components](../guides/components.mdx) explains how to write yours.

Both do the same thing: take the one you prefer. The large table only has one version, since its input
is a component already.

The server is a function that waits a little, then shows what it received.

New to ReScript? [Reading the examples](../reading-the-examples.md) explains the syntax they use.

## Everyday forms

| | |
| --- | --- |
| [Log in](./login.mdx) | Two required fields: the shortest useful form. |
| [Sign up](./sign-up.mdx) | A field that depends on another one, and errors when leaving a field. |
| [Contact](./contact.mdx) | Errors of the server, and a form that empties itself. |
| [Create a product](./product.mdx) | Strings in the inputs, numbers for the server. |
| [Convert one field](./book.mdx) | Five fields, and only one that is not a string for the server. |
| [Edit a profile](./profile.mdx) | Unsaved changes, cancel, and what the server saved. |

## Values that depend on each other

| | |
| --- | --- |
| [Country and city](./location.mdx) | Options that depend on another field. |
| [Choose a payment method](./payment.mdx) | Each choice has its own fields. |
| [Draft or publish](./article.mdx) | Two submit buttons, with different rules. |

## Nested forms and arrays

| | |
| --- | --- |
| [Two addresses](./checkout.mdx) | The same form used twice, once optional. |
| [Invoice](./invoice.mdx) | Lines to add, move and remove, with a total. |
| [Invite a team](./team.mdx) | An array of plain strings. |
| [Survey](./survey.mdx) | Arrays inside an array. |

## With a server or a browser

| | |
| --- | --- |
| [Check a username](./username.mdx) | Ask the server while the user types. |
| [Cancel a submit](./dialog.mdx) | A dialog that closes before the server answers. |
| [Keep a draft](./draft.mdx) | Autosave in the browser. |
| [Search filters](./filters.mdx) | A form without a submit, in the address of the page. |
| [Upload a picture](./upload.mdx) | A file, with its type and size. |
| [Check again on the server](./ticket.mdx) | The same rules in a Server Function. |

## Demanding forms

| | |
| --- | --- |
| [A form in steps](./wizard.mdx) | Check one step at a time. |
| [A large table](./stock.mdx) | 400 inputs, with one `React.memo`. |
| [Accessible errors](./accessible.mdx) | Focus the first error, list the others. |
| [Custom inputs](./recipe.mdx) | Stars and tags. |
| [Use a schema](./booking.mdx) | Sury instead of the rules. |

## Beyond the web

| | |
| --- | --- |
| [React Native](./native.mdx) | The same form, with native components. |
