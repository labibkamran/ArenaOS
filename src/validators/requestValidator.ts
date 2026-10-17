// Parses a request value with a zod schema and maps failures to VALIDATION_ERROR
import { z, ZodType, ZodTypeDef } from "zod";
import { validationError } from "../middleware/errorHandler";

export const idString = z.string().regex(/^[A-Za-z0-9_.:-]{1,64}$/);
export const dateString = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}$/)
  .refine((value) => !Number.isNaN(Date.parse(`${value}T00:00:00Z`)) && new Date(`${value}T00:00:00Z`).toISOString().startsWith(value));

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
