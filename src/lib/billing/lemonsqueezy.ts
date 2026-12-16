import { createHmac, randomBytes, timingSafeEqual } from "node:crypto";

export function requestId(): string {
  return `req_${randomBytes(6).toString("hex")}`;
}

/** Lemon Squeezy 用 X-Signature: HMAC-SHA256(rawBody, signingSecret) 的十六进制。 */
export function verifyLemonSignature(rawBody: string, signature: string | null, secret: string | undefined): boolean {
  if (!secret) return false;
  if (!signature) return false;
  const expected = createHmac("sha256", secret).update(rawBody, "utf8").digest("hex");
  const a = Buffer.from(expected, "utf8");
  const b = Buffer.from(signature.trim().toLowerCase(), "utf8");
  return a.length === b.length && timingSafeEqual(a, b);
}
