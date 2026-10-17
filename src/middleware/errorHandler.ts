// Contract error type and the middleware that renders every non-2xx body
import { NextFunction, Request, Response } from "express";

export class ApiError extends Error {
  constructor(
    public status: number,
    public code: string,
    message: string,
    public details: Record<string, unknown> = {},
  ) {
    super(message);
  }
}

export function validationError(fields: string[], message = "Request validation failed."): ApiError {
  return new ApiError(400, "VALIDATION_ERROR", message, { fields });
}

export function notFoundHandler(req: Request, _res: Response, next: NextFunction): void {
  next(new ApiError(404, "NOT_FOUND", `No route for ${req.method} ${req.path}.`));
}

export function errorHandler(error: unknown, _req: Request, res: Response, _next: NextFunction): void {
  const parserError = error as { type?: string };
  let apiError: ApiError;
  if (error instanceof ApiError) apiError = error;
  else if (parserError.type === "entity.too.large") apiError = new ApiError(413, "PAYLOAD_TOO_LARGE", "Request body exceeds 1 MB.");
  else if (parserError.type === "entity.parse.failed") apiError = validationError([], "Malformed JSON body.");
  else {
    console.error(error);
    apiError = new ApiError(500, "INTERNAL_ERROR", "Unexpected server error.");
  }
  res.status(apiError.status).json({
    error: { code: apiError.code, message: apiError.message, details: apiError.details },
  });
}
