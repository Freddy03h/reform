const useCases = (label, names) => ({
  type: "category",
  label,
  collapsed: false,
  items: names.map((name) => `use-cases/${name}`),
});

export default {
  docs: [
    "getting-started",
    {
      type: "category",
      label: "Guides",
      collapsed: false,
      items: ["rules", "errors", "sending", "nested", "rendering", "inputs", "migrating"].map(
        (name) => `guides/${name}`,
      ),
    },
    "api",
    {
      type: "category",
      label: "Use cases",
      link: { type: "doc", id: "use-cases/index" },
      items: [
        useCases("Everyday forms", ["login", "sign-up", "contact", "product", "profile"]),
        useCases("Values that depend on each other", ["location", "payment", "article"]),
        useCases("Nested forms and lists", ["checkout", "invoice", "team", "survey"]),
        useCases("With a server or a browser", ["username", "draft", "filters", "upload"]),
        useCases("Demanding forms", ["wizard", "stock", "accessible", "recipe"]),
      ],
    },
  ],
};
