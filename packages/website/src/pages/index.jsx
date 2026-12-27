import Link from "@docusaurus/Link";
import Layout from "@theme/Layout";
import CodeBlock from "@theme/CodeBlock";
import { make as Product } from "examples/src/Product.res.mjs";
import source from "examples/src/Product.res?source";

const points = [
  [
    "The compiler knows your fields",
    "Price only accepts what a price holds. Rename a field and the compiler shows every place to change.",
  ],
  [
    "Sends values, not strings",
    "Rules convert while they check. Your server function receives a float, never a string that was probably valid.",
  ],
  [
    "Forms made of forms",
    "Write an address once. Use it alone, as an option, in a variant or in an array, as deep as you need.",
  ],
  [
    "Plain React state",
    "Read the values in your component. Fields are memoized, so React Compiler or one memo keeps four hundred inputs fast.",
  ],
];

// The form of the page, without the part that only displays it
const rules = source.slice(0, source.indexOf("// 3.")).trim();

export default function Home() {
  return (
    <Layout description="Type-safe forms for ReScript and React">
      <main className="home">
        <header className="home-intro">
          <h1>Forms the compiler can check</h1>
          <p>
            ReForm is a small library for ReScript and React. Describe what the user types and what you
            want to send. It takes care of what happens in between.
          </p>
          <p className="home-links">
            <Link className="button button--primary button--lg" to="/docs/getting-started">
              Get started
            </Link>
            <Link to="/docs/use-cases">See the use cases</Link>
          </p>
        </header>
        <section className="home-demo" aria-label="Example">
          <div className="example-form">
            <Product />
          </div>
          <CodeBlock language="rescript">{rules}</CodeBlock>
        </section>
        <section className="home-points">
          {points.map(([title, text]) => (
            <div key={title}>
              <h2>{title}</h2>
              <p>{text}</p>
            </div>
          ))}
        </section>
      </main>
    </Layout>
  );
}
