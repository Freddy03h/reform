import { useEffect, useState } from "react";
import CodeBlock from "@theme/CodeBlock";
import TabItem from "@theme/TabItem";
import Tabs from "@theme/Tabs";
import { received } from "examples/src/Server.res.mjs";

// The text of each file, in tabs when there are several
function Sources({ files }) {
  const sources = Object.entries(files);

  if (sources.length === 1) {
    const [[name, source]] = sources;
    return (
      <CodeBlock language="rescript" title={name}>
        {source}
      </CodeBlock>
    );
  }

  return (
    <Tabs>
      {sources.map(([name, source]) => (
        <TabItem key={name} value={name}>
          <CodeBlock language="rescript">{source}</CodeBlock>
        </TabItem>
      ))}
    </Tabs>
  );
}

// A live form with what the server received, then its source
function Live({ of: { make: Form }, files }) {
  const [sent, setSent] = useState();

  useEffect(() => {
    received.contents = setSent;
    return () => {
      received.contents = () => {};
    };
  }, []);

  return (
    <>
      <div className="example-form">
        <Form />
      </div>
      {sent !== undefined && (
        <div className="example-sent">
          <p>Received by the server</p>
          <pre>{JSON.stringify(sent, (_, value) => (value === undefined ? null : value), 2)}</pre>
        </div>
      )}
      <Sources files={files} />
    </>
  );
}

// `short` is the same form, written with reusable components. The choice is kept from page to page.
export default function Example({ short, ...plain }) {
  return (
    <div className="example">
      {short ? (
        <Tabs lazy groupId="example-version">
          <TabItem value="html" label={short.plainLabel ?? "Plain HTML"} default>
            <Live {...plain} />
          </TabItem>
          <TabItem value="components" label="With your components">
            <Live {...short} />
          </TabItem>
        </Tabs>
      ) : (
        <Live {...plain} />
      )}
    </div>
  );
}
