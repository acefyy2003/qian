import { NextResponse } from "next/server";

export type ErrorCode =
  | "bad_request"
  | "unauthorized"
  | "forbidden"
  | "not_found"
  | "payload_too_large"
  | "unsupported_media_type"
  | "insufficient_credits"
  | "rate_limited"
  | "budget_exceeded"
  | "provider_error"
  | "internal_error";

const STATUS: Record<ErrorCode, number> = {
  bad_request: 400,
  unauthorized: 401,
  forbidden: 403,
  not_found: 404,
  payload_too_large: 413,
  unsupported_media_type: 415,
  insufficient_credits: 402,
  rate_limited: 429,
  budget_exceeded: 503,
  provider_error: 502,
  internal_error: 500,
};

export class ApiError extends Error {
  code: ErrorCode;
  status: number;
  details?: unknown;

  constructor(code: ErrorCode, message: string, details?: unknown) {
    super(message);
    this.code = code;
    this.status = STATUS[code];
    this.details = details;
  }
}

export function json(data: unknown, init?: ResponseInit) {
  return NextResponse.json(data, {
    ...init,
    headers: {
      "Cache-Control": "no-store",
      ...(init?.headers ?? {}),
    },
  });
}

export function errorResponse(err: unknown, requestId: string) {
  if (err instanceof ApiError) {
    return json(
      {
        error: {
          code: err.code,
          message: err.message,
          details: err.details ?? null,
          request_id: requestId,
        },
      },
      {
        status: err.status,
        headers: err.code === "rate_limited" ? { "Retry-After": "60" } : undefined,
      },
    );
  }
  return json(
    {
      error: {
        code: "internal_error" satisfies ErrorCode,
        message: "服务内部错误，请稍后重试或联系支持",
        request_id: requestId,
      },
    },
    { status: 500 },
  );
}
