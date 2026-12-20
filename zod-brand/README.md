# Distinguish validated email addresses and UUIDs with Zod brands

With `demo(email: string, uuid: string)` TypeScript accepts the arguments in either order. Parse each value at the boundary with Zod 4 and use the inferred brands in the function signature.

```typescript
import z from "zod";

const EmailSchema = z.email().brand<"Email">();
const UuidSchema = z.uuid().brand<"UUID">();

type Email = z.infer<typeof EmailSchema>;
type UUID = z.infer<typeof UuidSchema>;

function demo(email: Email, id: UUID) {
  console.log(`Email: ${email}, UUID: ${id}`);
}

// demo("user@example.com", "123e4567-e89b-12d3-a456-426614174000"); // fails
// Argument of type 'string' is not assignable to parameter of type 'string & $brand<"Email">'.
//   Type 'string' is not assignable to type '$brand<"Email">'.

const email = EmailSchema.parse("user@example.com");
const id = UuidSchema.parse("123e4567-e89b-12d3-a456-426614174000");

demo(email, id); // works
```

Try `demo(id, email)` to see the type error. The runtime values remain strings. Validation happens during `parse`, so a type assertion would bypass the check. [Video that prompted the experiment](https://www.youtube.com/watch?v=FGqTX7Mmn2w).
