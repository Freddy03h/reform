import { themes } from "prism-react-renderer";

const repository = "https://github.com/Freddy03h/reform";

// `import source from "examples/src/Login.res?source"` gives the text of the file
const sourceImports = () => ({
  name: "source-imports",
  configureWebpack: () => ({
    module: { rules: [{ resourceQuery: /source/, type: "asset/source" }] },
  }),
});

export default {
  title: "ReForm",
  tagline: "Type-safe forms for ReScript and React",
  favicon: "img/icon.svg",
  url: "https://freddy03h.github.io",
  baseUrl: "/reform/",
  onBrokenLinks: "throw",
  onBrokenAnchors: "throw",
  markdown: { hooks: { onBrokenMarkdownLinks: "throw" } },
  presets: [
    [
      "classic",
      {
        docs: { sidebarPath: "./sidebars.mjs", editUrl: `${repository}/edit/master/packages/website/` },
        blog: false,
        theme: { customCss: "./src/css/custom.css" },
      },
    ],
  ],
  plugins: [sourceImports],
  themeConfig: {
    navbar: {
      title: "ReForm",
      logo: { alt: "", src: "img/icon.svg" },
      items: [
        { to: "/docs/getting-started", label: "Getting started", position: "left" },
        { to: "/docs/use-cases", label: "Use cases", position: "left" },
        { to: "/docs/api", label: "API", position: "left" },
        { href: repository, label: "GitHub", position: "right" },
      ],
    },
    footer: {
      copyright:
        'MIT licensed. A maintained fork of <a href="https://github.com/rescriptbr/reform">rescriptbr/reform</a>, started by Gabriel Rubens and its contributors.',
    },
    colorMode: { respectPrefersColorScheme: true },
    prism: {
      theme: themes.github,
      darkTheme: themes.vsDark,
      additionalLanguages: ["rescript"],
    },
  },
};
