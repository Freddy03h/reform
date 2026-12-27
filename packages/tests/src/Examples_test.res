// Each example is used as a person would: by typing in its inputs and pressing its buttons
open Vitest
open TestUtils

module Server = Examples.Server

@new
external makeFile: (array<string>, string, {"type": string}) => Examples.Browser.File.t = "File"
@val @scope("localStorage") external clearStorage: unit => unit = "clear"

let received = ref(None)

let startWith = async element => {
  Server.delay := 0
  Server.received := (values => received := values)
  received := None
  await mount(element)
}

let sleep = ms =>
  React.act(() => Promise.make((resolve, _) => setTimeout(() => resolve(), ms)->ignore))
external json: 'a => JSON.t = "%identity"
let sent = () => received.contents->Option.map(json)

let texts = (page, selector) =>
  page->Dom.all(selector)->Array.map(Dom.textContent)->Array.filter(text => text != "")
let errors = page => page->texts("[role=alert]")

// Finds an input by the text of its label, as a person does
let input = (page, ~nth=0, label) =>
  page
  ->Dom.all("label")
  ->Array.filter(element => element->Dom.ownText == label)
  ->Array.get(nth)
  ->Option.flatMap(element =>
    switch element->Dom.querySelector("input, textarea, select") {
    | Some(_) as found => found
    | None => page->Dom.querySelector(`[id="${element->Dom.htmlFor}"]`)
    }
  )
  ->Option.getOrThrow

let fill = (page, ~nth=?, label, value) => act(() => page->input(~nth?, label)->Dom.setValue(value))
let check = (page, label) => act(() => page->input(label)->Dom.click)
let value = (page, ~nth=?, label) => page->input(~nth?, label)->Dom.value

let button = (page, ~nth=0, label) =>
  page
  ->Dom.all("button")
  ->Array.filter(element =>
    element->Dom.textContent == label || element->Dom.getAttribute("aria-label") == Some(label)
  )
  ->Array.get(nth)
  ->Option.getOrThrow

let press = async (page, ~nth=?, label) => {
  await act(() => page->button(~nth?, label)->Dom.click)
  await sleep(5)
}

afterEach(async () => {
  await cleanup()
  clearStorage()
})

type page = {make: React.component<{.}>}

// Every example, by the path of its file
let files: dict<
  page,
> = %raw(`import.meta.glob("../../{examples,short-examples}/src/*.res.mjs", {eager: true})`)

// Each one exists twice: in plain HTML, and with the components of `Fields`. Both must work the same.
let versions = ["examples", "short-examples"]

versions->Array.forEach(version =>
  describe(version, () => {
    let start = name => {
      let {make} = files->Dict.get(`../../${version}/src/${name}.res.mjs`)->Option.getOrThrow
      startWith(React.createElement(make, Object.make()))
    }

    test(
      "Login",
      async () => {
        let page = await start("Login")
        await page->press("Log in")
        expect(page->errors)->toEqual(["Not a valid email", "Required"])
        await page->fill("Email", "ada@example.com")
        await page->fill("Password", "secret")
        expect(page->errors)->toEqual([])
        await page->press("Log in")
        expect(sent())->toEqual(Some(json({"email": "ada@example.com", "password": "secret"})))
      },
    )

    test(
      "SignUp: the confirmation follows the password",
      async () => {
        let page = await start("SignUp")
        await page->fill("Email", "ada@example.com")
        await page->fill("Password", "long enough")
        await page->fill("Password again", "long")
        expect(page->errors)->toEqual([])
        await page->press("Create my account")
        expect(page->errors)->toEqual(["The passwords differ", "Please accept the terms"])
        await page->fill("Password again", "long enough")
        await page->check("I accept the terms")
        expect(page->errors)->toEqual([])
        await page->fill("Password", "long enough!")
        expect(page->errors)->toEqual(["The passwords differ"])
        await page->fill("Password again", "long enough!")
        await page->press("Create my account")
        expect(sent())->toEqual(
          Some(json({"email": "ada@example.com", "password": "long enough!"})),
        )
      },
    )

    test(
      "SignUp: a field is checked when the user leaves it",
      async () => {
        let page = await start("SignUp")
        await act(() => page->input("Email")->Dom.focus)
        await page->fill("Email", "ada")
        expect(page->errors)->toEqual([])
        await act(() => page->input("Password")->Dom.focus)
        expect(page->errors)->toEqual(["Not a valid email"])
      },
    )

    test(
      "Product: sends numbers",
      async () => {
        let page = await start("Product")
        await page->fill("Name", "Book")
        await page->fill("Price", "0")
        await page->press("Save")
        expect(page->errors)->toEqual(["Must be more than 0"])
        await page->fill("Price", "19.90")
        await page->press("Save")
        expect(sent())->toEqual(Some(json({"name": "Book", "price": 19.9, "stock": None})))
        await page->fill("Stock (blank when unlimited)", "12")
        await page->press("Save")
        expect(sent())->toEqual(Some(json({"name": "Book", "price": 19.9, "stock": 12})))
      },
    )

    test(
      "Contact: errors of the server, then an empty form",
      async () => {
        let page = await start("Contact")
        await page->fill("Email", "me@example.org")
        await page->fill("Message", "see http://spam")
        await page->press("Send")
        expect(page->errors)->toEqual(["Our spam filter refused this message"])
        await page->fill("Message", "Hello")
        await page->press("Send")
        expect(page->errors)->toEqual(["This domain does not receive emails"])
        await page->fill("Email", "me@example.com")
        expect(page->errors)->toEqual([])
        await page->press("Send")
        expect((page->value("Email"), page->value("Message")))->toEqual(("", ""))
        expect(page->errors)->toEqual([])
        expect(sent())->toEqual(Some(json({"email": "me@example.com", "message": "Hello"})))
      },
    )

    test(
      "Book: only the price is converted",
      async () => {
        let page = await start("Book")
        await page->press("Save")
        expect(page->errors)->toEqual(["Required", "Required", "Required", "Must be a number"])
        await page->fill("Title", "Pluto")
        await page->fill("Author", "Urasawa")
        await page->fill("Publisher", "Kana")
        await page->fill("Price", "7.5")
        await page->press("Save")
        expect(sent())->toEqual(
          Some(
            json({
              "title": "Pluto",
              "author": "Urasawa",
              "publisher": "Kana",
              "summary": "",
              "price": 7.5,
            }),
          ),
        )
      },
    )

    test(
      "Dialog: closing it cancels the request",
      async () => {
        let page = await start("Dialog")
        Server.delay := 5
        await page->fill("Email", "ada@example.com")
        await page->press("Invite")
        expect(page->Dom.textContent)->toContain("Sending… close to cancel")
        await page->press("Close")
        expect(sent())->toEqual(Some(json("Cancelled before the answer")))
        await sleep(40)
        expect(sent())->toEqual(Some(json("Cancelled before the answer")))
        await page->press("Invite someone")
        await page->fill("Email", "ada@example.com")
        await page->press("Invite")
        await sleep(40)
        expect(page->texts("[role=status]"))->toEqual(["Invited"])
        expect(sent())->toEqual(Some(json({"email": "ada@example.com"})))
      },
    )

    test(
      "Native: the same form, with React Native components",
      async () => {
        let page = await start("Native")
        let field = label => page->Dom.get(`input[aria-label="${label}"]`)
        let submit = async () => {
          await act(() => page->Dom.get("[role=button], button")->Dom.click)
          await sleep(5)
        }
        let hasText = text => page->Dom.textContent->String.includes(text)
        let focused = () => Dom.activeElement->Dom.getAttribute("aria-label")
        await submit()
        expect((hasText("Required"), hasText("Must be a number")))->toEqual((true, true))
        expect(focused())->toEqual(Some("Weight (kg)"))
        await act(() => field("Weight (kg)")->Dom.setValue("1.5"))
        await act(() => field("Recipient")->Dom.setValue("Ada"))
        await act(() => field("Recipient")->Dom.pressKey("Enter"))
        expect(focused())->toEqual(Some("City"))
        await act(() => field("Recipient")->Dom.focus)
        await act(() => field("City")->Dom.pressKey("Enter"))
        expect(focused())->toEqual(Some("City"))
        await act(() => field("City")->Dom.setValue("Paris"))
        await act(() => field("Fragile")->Dom.click)
        expect((hasText("Required"), hasText("Must be a number")))->toEqual((false, false))
        await act(() => field("City")->Dom.pressKey("Enter"))
        await sleep(5)
        expect(sent())->toEqual(
          Some(json({"weight": 1.5, "isFragile": true, "recipient": "Ada", "city": "Paris"})),
        )
      },
    )

    test(
      "Username: checked while typing, a late answer is ignored",
      async () => {
        let page = await start("Username")
        await page->fill("Username", "ada")
        await sleep(330)
        expect(page->errors)->toEqual(["Already taken"])
        await page->fill("Username", "ad")
        await page->fill("Username", "ada")
        await sleep(100)
        await page->fill("Username", "ada2")
        await sleep(330)
        expect(page->errors)->toEqual([])
        await page->press("Reserve")
        expect(sent())->toEqual(Some(json({"username": "ada2"})))
      },
    )

    test(
      "Checkout: the same form for two addresses",
      async () => {
        let page = await start("Checkout")
        await page->fill("Street", "1 Main Street")
        await page->fill("City", "Paris")
        await page->check("Bill to the same address")
        await page->press("Order")
        expect(page->errors)->toEqual(["Required", "Required"])
        await page->fill(~nth=1, "Street", "2 Side Street")
        await page->fill(~nth=1, "City", "Lyon")
        await page->press("Order")
        expect(sent())->toEqual(
          Some(
            json({
              "shipping": {"street": "1 Main Street", "city": "Paris"},
              "billing": {"street": "2 Side Street", "city": "Lyon"},
            }),
          ),
        )
        await page->check("Bill to the same address")
        await page->press("Order")
        expect(sent())->toEqual(
          Some(json({"shipping": {"street": "1 Main Street", "city": "Paris"}, "billing": None})),
        )
      },
    )

    test(
      "Payment: only the fields of the chosen method count",
      async () => {
        let page = await start("Payment")
        await page->fill("Card number", "42424242")
        expect(page->value("Card number"))->toEqual("4242 4242")
        await page->press("Pay")
        expect(page->errors)->toEqual(["16 digits expected", "MM/YY expected"])
        await page->check("Bank transfer")
        expect(page->errors)->toEqual([])
        await page->fill("IBAN", "FR76")
        await page->press("Pay")
        expect(sent())->toEqual(
          Some(json({"method": Examples.PaymentForm.Transfer({iban: "FR76"})})),
        )
        await page->check("On delivery")
        await page->press("Pay")
        expect(sent())->toEqual(Some(json({"method": Examples.PaymentForm.OnDelivery})))
      },
    )

    test(
      "Invoice: totals, moves and removals",
      async () => {
        let page = await start("Invoice")
        let total = () => page->texts("output")
        expect(total())->toEqual(["Total: 9.00"])
        await page->press("Send the invoice")
        expect(page->errors)->toEqual(["Required", "Required", "Must be a number"])
        await page->press(~nth=1, "Move up")
        expect((page->value("Item"), page->value(~nth=1, "Item")))->toEqual(("", "Notebook"))
        await page->fill("Item", "Pen")
        await page->fill("Price", "1.5")
        expect(total())->toEqual(["Total: 10.50"])
        await page->press(~nth=1, "Remove")
        await page->press("Remove")
        await page->fill("Customer", "Ada")
        await page->press("Send the invoice")
        expect(page->errors)->toEqual(["Add at least one line"])
        await page->press("Add a line")
        expect(page->errors)->toEqual([])
        await page->fill("Item", "Pen")
        await page->fill("Price", "2")
        await page->press("Send the invoice")
        expect(sent())->toEqual(
          Some(json({"customer": "Ada", "lines": [{"label": "Pen", "quantity": 1, "price": 2}]})),
        )
      },
    )

    test(
      "Team: a list of plain strings",
      async () => {
        let page = await start("Team")
        await page->fill(~nth=1, "Email", "ada@example.com")
        await page->press("Invite")
        expect(page->errors)->toEqual(["Already in the team", "Already in the team"])
        await act(() => page->input(~nth=1, "Email")->Dom.focus)
        await page->press("Remove")
        expect(page->errors)->toEqual([])
        expect(Dom.activeElement === page->input("Email"))->toEqual(true)
        await page->press("Invite")
        expect(sent())->toEqual(Some(json({"emails": ["ada@example.com"]})))
      },
    )

    test(
      "Survey: a list in a list",
      async () => {
        let page = await start("Survey")
        await page->press("Add a question")
        await page->fill("Question", "First")
        await page->fill("Choice 1", "A")
        await page->fill("Choice 2", "B")
        await page->fill(~nth=1, "Question", "Second")
        await page->fill(~nth=1, "Choice 1", "C")
        await page->press("Publish")
        expect(page->errors)->toEqual(["Required"])
        await page->press("Remove this question")
        expect(page->errors)->toEqual(["Required"])
        await page->press(~nth=1, "Remove")
        expect(page->errors)->toEqual(["At least two choices"])
        await page->press("Add a choice")
        await page->fill("Choice 2", "D")
        await page->press("Publish")
        expect(sent())->toEqual(
          Some(json({"questions": [{"title": "Second", "choices": ["C", "D"]}]})),
        )
      },
    )

    test(
      "Wizard: one step at a time",
      async () => {
        let page = await start("Wizard")
        await page->press("Next")
        expect(page->errors)->toEqual(["Required", "Not a valid email"])
        await page->fill("Name", "Ada")
        await page->fill("Email", "ada@example.com")
        await page->press("Next")
        expect(page->errors)->toEqual([])
        await page->press("Next")
        expect(page->errors)->toEqual(["Required"])
        await page->press("Back")
        expect(page->value("Name"))->toEqual("Ada")
        await page->press("Next")
        await page->fill("Plan", "pro")
        await page->press("Next")
        expect(sent())->toEqual(None)
        await page->press("Subscribe")
        expect(sent())->toEqual(
          Some(json({"name": "Ada", "email": "ada@example.com", "plan": "pro", "seats": "1"})),
        )
      },
    )

    test(
      "Draft: kept, found again, then dropped once published",
      async () => {
        let page = await start("Draft")
        await page->fill("Note", "Hello")
        await sleep(530)
        expect(page->texts("[role=status]"))->toEqual(["Draft kept in this browser"])
        await cleanup()
        let page = await start("Draft")
        expect(page->value("Note"))->toEqual("Hello")
        await page->press("Publish")
        await sleep(530)
        expect(page->value("Note"))->toEqual("")
        expect(Examples.Browser.Storage.get(Examples.Draft.key))->toEqual(None)
      },
    )

    test(
      "Draft: an emptied note is not found again",
      async () => {
        let page = await start("Draft")
        await page->fill("Note", "Hello")
        await sleep(530)
        await page->fill("Note", "")
        await sleep(530)
        expect(Examples.Browser.Storage.get(Examples.Draft.key))->toEqual(None)
        expect(page->texts("[role=status]"))->toEqual([])
      },
    )

    test(
      "Profile: unsaved changes, cancel, and what the server returns",
      async () => {
        let page = await start("Profile")
        let status = () => page->texts("[role=status]")
        await page->fill("Name", "Grace")
        expect(status())->toEqual(["Unsaved changes"])
        await page->fill("Name", "Ada")
        expect(status())->toEqual([])
        await page->fill("Name", "Grace")
        await page->press("Cancel my changes")
        expect(page->value("Name"))->toEqual("Ada")
        await page->fill("Name", " Grace ")
        await page->press("Save")
        expect(page->value("Name"))->toEqual("Grace")
        expect(status())->toEqual([])
      },
    )

    test(
      "Location: the city depends on the country",
      async () => {
        let page = await start("Location")
        await page->fill("Country", "fr")
        await page->fill("City", "lyon")
        await page->fill("Country", "jp")
        expect(page->value("City"))->toEqual("")
        expect(page->input("City")->Dom.all("option")->Array.map(Dom.textContent))->toEqual([
          "Choose…",
          "Tokyo",
          "Osaka",
        ])
        await page->press("Save")
        expect(page->errors)->toEqual(["Required"])
      },
    )

    test(
      "Upload: a file is a value like any other",
      async () => {
        let page = await start("Upload")
        let pick = file =>
          act(
            () => {
              let picker = page->input("Picture")
              picker->Dom.defineFiles([file])
              picker->Dom.dispatchChange
            },
          )
        await page->fill("Title", "Cover")
        await page->press("Upload")
        expect(page->errors)->toEqual(["Required"])
        await pick(makeFile(["x"], "notes.txt", {"type": "text/plain"}))
        expect(page->errors)->toEqual(["Not an image"])
        await pick(makeFile(["x"], "cover.png", {"type": "image/png"}))
        expect(page->errors)->toEqual([])
        await page->press("Upload")
        expect(sent())->toEqual(Some(json({"title": "Cover", "file": "cover.png"})))
      },
    )

    test(
      "Filters: in the address of the page",
      async () => {
        let page = await start("Filters")
        expect(page->texts("li")->Array.length)->toEqual(5)
        await page->fill("Title", "a")
        await page->check("In stock")
        expect(page->texts("li"))->toEqual(["Akira"])
        expect(Examples.Browser.search)->toEqual("?query=a&stock=1")
        await cleanup()
        let page = await start("Filters")
        expect((page->value("Title"), page->texts("li")))->toEqual(("a", ["Akira"]))
        // Back to what the address said at first
        await page->fill("Title", "ab")
        await page->fill("Title", "a")
        expect(Examples.Browser.search)->toEqual("?query=a&stock=1")
        await page->fill("Title", "")
        await page->check("In stock")
        expect(Examples.Browser.search)->toEqual("")
      },
    )

    test(
      "Accessible: focuses the first error, and lists them",
      async () => {
        let page = await start("Accessible")
        await page->fill("Name", "Ada")
        await page->press("Send")
        expect(Dom.activeElement === page->input("Email"))->toEqual(true)
        expect(page->texts("nav li"))->toEqual([
          "Enter an email, like ada@example.com",
          "Say why you write",
        ])
        await act(() => page->Dom.get("nav li:last-child a")->Dom.click)
        expect(Dom.activeElement === page->input("Reason"))->toEqual(true)
        expect(page->input("Reason")->Dom.getAttribute("aria-describedby"))->toEqual(
          Some("Reason-error"),
        )
      },
    )

    test(
      "Article: each button has its own rules",
      async () => {
        let page = await start("Article")
        await page->fill("Title", "Forms")
        await page->press("Publish")
        expect(page->errors)->toEqual(["Required"])
        await page->press("Save the draft")
        expect(page->errors)->toEqual([])
        expect(sent())->toEqual(Some(json({"title": "Forms", "body": "", "intent": "Draft"})))
      },
    )

    test(
      "Recipe: custom inputs",
      async () => {
        let page = await start("Recipe")
        await page->fill("Recipe", "Cake")
        await page->press("Save")
        expect(page->errors)->toEqual(["Give it a rating"])
        await page->press("4 out of 5")
        await page->fill("Tags (Enter to add)", "easy")
        await act(() => page->input("Tags (Enter to add)")->Dom.pressKey("Enter"))
        await page->press("Remove dessert")
        await page->press("Save")
        expect(sent())->toEqual(Some(json({"name": "Cake", "rating": 4, "tags": ["easy"]})))
      },
    )

    test(
      "Booking: a schema instead of the rules",
      async () => {
        let page = await start("Booking")
        await page->fill("Guests", "two")
        await page->press("Book")
        expect(page->errors)->toEqual(["Required", "Not a valid email", "Must be a whole number"])
        await page->fill("Guests", "9")
        expect(page->errors)->toEqual(["Required", "Not a valid email", "Eight at most"])
        await page->fill("Name", "Ada")
        await page->fill("Email", "ada@example.com")
        await page->fill("Guests", "3")
        expect(page->errors)->toEqual([])
        await page->press("Book")
        expect(sent())->toEqual(
          Some(json({"name": "Ada", "email": "ada@example.com", "guests": 3})),
        )
      },
    )

    test(
      "Ticket: the server checks again, and knows what is left",
      async () => {
        let page = await start("Ticket")
        await page->fill("Seats", "0")
        await page->press("Reserve")
        expect(page->errors)->toEqual(["Not a valid email", "At least one"])
        await page->fill("Email", "ada@example.com")
        await page->fill("Seats", "5")
        await page->press("Reserve")
        expect(page->errors)->toEqual(["Only 4 left"])
        expect(sent())->toEqual(None)
        await page->fill("Seats", "3")
        expect(page->errors)->toEqual([])
        await page->press("Reserve")
        expect(sent())->toEqual(Some(json({"email": "ada@example.com", "seats": 3})))
      },
    )
  })
)

describe("Examples that exist once", () => {
  test("Reusable: the same inputs, written once", async () => {
    let page = await startWith(<ShortExamples.Reusable />)
    await page->press("Save")
    expect(page->errors)->toEqual(["Required", "Not a valid email", "Required"])
    await page->fill("Name", "Ada")
    await page->fill("Email", "ada@example.com")
    await page->fill("Password", "sample")
    await page->press("Show")
    expect(page->input("Password")->Dom.getAttribute("type"))->toEqual(Some("text"))
    await page->press("Save")
    expect(page->texts("[role=status]"))->toEqual(["Saved"])
  })

  test("Stock: a keystroke only renders its input", async () => {
    let page = await startWith(<Examples.Stock />)
    let renders = () => page->texts("small")
    let first = renders()
    expect(first->Array.length)->toEqual(400)
    await act(() => page->Dom.get("input[aria-label=Quantity]")->Dom.setValue("100"))
    let changed =
      renders()->Array.filterWithIndex((count, index) => first->Array.get(index) != Some(count))
    expect(changed)->toEqual(["2"])
  })
})

@module("node:fs") external readdir: string => array<string> = "readdirSync"
@module("node:fs") external readFile: (string, @as("utf8") _) => string = "readFileSync"

test("both versions of an example describe the same form", async () => {
  let folder = version => `packages/${version}/src`
  let sections = source => source->String.splitByRegExp(/^(?=\/\/ \d\. )/m)->Array.filterMap(x => x)
  let plainFiles = readdir(folder("examples"))

  readdir(folder("short-examples"))
  ->Array.filter(file => file->String.endsWith(".res") && plainFiles->Array.includes(file))
  ->Array.forEach(file => {
    let plain = readFile(`${folder("examples")}/${file}`)
    // The last section holds the components
    readFile(`${folder("short-examples")}/${file}`)
    ->sections
    ->Array.slice(~start=0, ~end=-1)
    ->Array.forEach(section => expect(plain)->toContain(section))
  })
})
