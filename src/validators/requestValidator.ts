// Parses a request value with a zod schema and maps failures to VALIDATION_ERROR
import { ZodType, ZodTypeDef } from "zod";
import { validationError } from "../middleware/errorHandler";

export function parseRequest<T>(schema: ZodType<T, ZodTypeDef, unknown>, value: unknown): T {
  const result = schema.safeParse(value ?? {});
  if (result.success) return result.data;
  const fields = [
    ...new Set(
      result.error.issues.flatMap((issue) =>
        issue.path.length === 0 ? ["body"] : [String(issue.path[0]), issue.path.join(".")],
      ),
    ),
  ];
  throw validationError(fields);
}
