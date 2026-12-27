---
title: Use cases
description: "Complete forms, with their source."
---

Each page is a form you can use, followed by all of its code. The inputs are plain HTML, repeated in
every example so that nothing is hidden. In your application you would write them once, as
[Reusable components](../guides/components.mdx) shows.

The server is a function that waits a little, then shows what it received.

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
| [Choose a payment method](./payment.mdx) | A variant: each choice has its own fields. |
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

## Demanding forms

| | |
| --- | --- |
| [A form in steps](./wizard.mdx) | Check one step at a time. |
| [A large table](./stock.mdx) | 400 inputs, without anything to optimize. |
| [Accessible errors](./accessible.mdx) | Focus the first error, list the others. |
| [Custom inputs](./recipe.mdx) | Stars and tags. |

## Beyond the web

| | |
| --- | --- |
| [React Native](./native.mdx) | The same form, with native components. |
