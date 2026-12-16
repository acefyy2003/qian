import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import { eq } from "drizzle-orm";
import type { Db } from "@/lib/db";
import { apiKeys, users } from "@/lib/db/schema";
import { ApiError } from "@/lib/http";

/**
 * API Key 设计：
 * - 明文形如 qk_live_<32hex>，只在校验创建时返回一次；
 * - DB 只存 sha256 与 12 位前缀，前缀用于 O(1) 定位，避免全表哈希比对；
 * - 校验时再做 timingSafeEqual，防止时序侧信道。
 */
const KEY_PREFIX_LEN = 12;

export function hashApiKey(plain: string): string {
  return createHash("sha256").update(plain, "utf8").digest("hex");
}

export function generateApiKey(mode: "live" | "test" = "live"): {
  plain: string;
  prefix: string;
  hash: string;
} {
  const plain = `qk_${mode}_${randomBytes(16).toString("hex")}`;
  return { plain, prefix: plain.slice(0, KEY_PREFIX_LEN), hash: hashApiKey(plain) };
}

export interface AuthContext {
  userId: string;
  userEmail: string;
  plan: string;
  apiKeyId: string;
  creditState: { planCredits: number; packCredits: number };
}

function extractKey(req: Request): string | null {
  const auth = req.headers.get("authorization");
  if (auth?.toLowerCase().startsWith("bearer ")) return auth.slice(7).trim();
  const direct = req.headers.get("x-api-key");
  return direct?.trim() || null;
}

export async function authenticate(db: Db, req: Request): Promise<AuthContext> {
  const plain = extractKey(req);
  if (!plain || !plain.startsWith("qk_")) {
    throw new ApiError("unauthorized", "缺少 API Key。请使用 Authorization: Bearer <key>。");
  }

  const prefix = plain.slice(0, KEY_PREFIX_LEN);
  const rows = await db
    .select({
      keyId: apiKeys.id,
      hash: apiKeys.hash,
      revokedAt: apiKeys.revokedAt,
      userId: users.id,
      email: users.email,
      plan: users.plan,
      planCredits: users.planCredits,
      packCredits: users.packCredits,
    })
    .from(apiKeys)
    .innerJoin(users, eq(users.id, apiKeys.userId))
    .where(eq(apiKeys.prefix, prefix))
    .limit(1);

  const row = rows[0];
  if (!row || row.revokedAt) {
    throw new ApiError("unauthorized", "API Key 无效或已吊销。");
  }

  const a = Buffer.from(hashApiKey(plain), "utf8");
  const b = Buffer.from(row.hash, "utf8");
  if (a.length !== b.length || !timingSafeEqual(a, b)) {
    throw new ApiError("unauthorized", "API Key 无效或已吊销。");
  }

  // 异步更新最后使用时间，不阻塞请求
  void db
    .update(apiKeys)
    .set({ lastUsedAt: new Date() })
    .where(eq(apiKeys.id, row.keyId))
    .catch(() => {});

  return {
    userId: row.userId,
    userEmail: row.email,
    plan: row.plan,
    apiKeyId: row.keyId,
    creditState: { planCredits: row.planCredits, packCredits: row.packCredits },
  };
}
