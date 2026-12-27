import { useEffect, useState } from "react";
import CodeBlock from "@theme/CodeBlock";
import TabItem from "@theme/TabItem";
import Tabs from "@theme/Tabs";
import { received } from "examples/src/Server.res.mjs";

// A live form with what the server received, then its source: `files` gives the text of each file
export default function Example({ of: { make: Form }, files }) {
  const [sent, setSent] = useState();
  const sources = Object.entries(files);

  useEffect(() => {
    received.contents = setSent;
    return () => {
      received.contents = () => {};
    };
  }, []);

  return (
    <div className="example">
      <div className="example-form">
        <Form />
      </div>
      {sent !== undefined && (
        <div className="example-sent">
          <p>Received by the server</p>
          <pre>{JSON.stringify(sent, (_, value) => (value === undefined ? null : value), 2)}</pre>
        </div>
      )}
      {sources.length === 1 ? (
        <CodeBlock language="rescript" title={sources[0][0]}>
          {sources[0][1]}
        </CodeBlock>
      ) : (
        <Tabs>
          {sources.map(([name, source]) => (
            <TabItem key={name} value={name}>
              <CodeBlock language="rescript">{source}</CodeBlock>
            </TabItem>
          ))}
        </Tabs>
      )}
    </div>
  );
}
