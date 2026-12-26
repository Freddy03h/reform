import { useEffect, useState } from "react";
import CodeBlock from "@theme/CodeBlock";
import { received } from "examples/src/Server.res.mjs";

// A live form next to what the server received, then its source
export default function Example({ of: { make: Form }, source, name }) {
  const [sent, setSent] = useState();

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
      <CodeBlock language="rescript" title={`${name}.res`}>
        {source}
      </CodeBlock>
    </div>
  );
}
