const useCases = (label, names) => ({
  type: "category",
  label,
  collapsed: false,
  items: names.map((name) => `use-cases/${name}`),
});

export default {
  docs: [
    "getting-started",
    "reading-the-examples",
    {
      type: "category",
      label: "Guides",
      collapsed: false,
      items: [
        "how-it-works",
        "rules",
        "schemas",
        "errors",
        "sending",
        "react-actions",
        "nested",
        "splitting",
        "rendering",
        "components",
        "migrating",
      ].map((name) => `guides/${name}`),
    },
    "api",
    {
      type: "category",
      label: "Use cases",
      link: { type: "doc", id: "use-cases/index" },
      items: [
        useCases("Everyday forms", ["login", "sign-up", "contact", "product", "book", "profile"]),
        useCases("Values that depend on each other", ["location", "payment", "article"]),
        useCases("Nested forms and arrays", ["checkout", "invoice", "team", "survey"]),
        useCases("With a server or a browser", ["username", "dialog", "draft", "filters", "upload", "ticket"]),
        useCases("Demanding forms", ["wizard", "stock", "accessible", "recipe", "booking"]),
        useCases("Beyond the web", ["native"]),
      ],
    },
  ],
};
