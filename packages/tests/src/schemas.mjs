// The same schema as in `StandardSchema_test.res`, for the libraries that have no ReScript types
import * as v from "valibot";
import * as z from "zod";

export const zod = z
  .object({
    title: z.string().min(1, "Required"),
    price: z.string().min(1, "Not a number").pipe(z.coerce.number("Not a number")),
    password: z.string(),
    again: z.string(),
    lines: z.array(z.object({ label: z.string().min(1, "Required") })),
  })
  .refine(({ password, again }) => password === again, {
    path: ["again"],
    message: "The passwords differ",
  });

export const valibot = v.pipe(
  v.object({
    title: v.pipe(v.string(), v.minLength(1, "Required")),
    price: v.pipe(
      v.string(),
      v.minLength(1, "Not a number"),
      v.transform(Number),
      v.number("Not a number"),
    ),
    password: v.string(),
    again: v.string(),
    lines: v.array(v.object({ label: v.pipe(v.string(), v.minLength(1, "Required")) })),
  }),
  v.forward(
    v.check(({ password, again }) => password === again, "The passwords differ"),
    ["again"],
  ),
);

export const slow = z.string().refine(async () => true);
