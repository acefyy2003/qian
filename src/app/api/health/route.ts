import { sql } from "drizzle-orm";
import { getDb } from "@/lib/db";
import { queryRows } from "@/lib/db/raw";
import { env } from "@/lib/env";
import { json } from "@/lib/http";
import { dailySpendMicros } from "@/lib/quota/rate-limit";
import { storageDriver } from "@/lib/storage";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/** GET /api/health —— 给 UptimeRobot / Better Stack 探活用，同时暴露关键依赖状态与当日成本。 */
export async function GET() {
  const checks: Record<string, unknown> = {};
  let ok = true;

  try {
    const db = await getDb();
    await queryRows(db, sql`select 1 as ok`);
    checks.db = { status: "ok", driver: env().DATABASE_URL ? "postgres" : "pglite" };

    const spend = await dailySpendMicros(db);
    checks.budget = {
      today_spend_yuan: +(spend / 1e6).toFixed(4),
      daily_limit_yuan: env().DAILY_OCR_BUDGET_YUAN,
    };
  } catch (err) {
    ok = false;
    checks.db = { status: "error", message: err instanceof Error ? err.message : String(err) };
  }

  checks.ocr = { provider: env().OCR_PROVIDER, fallback: env().OCR_PROVIDER === "mock" ? "none" : "auto" };
  checks.storage = { driver: storageDriver() };
  checks.llm = { enabled: env().LLM_ENABLED };

  return json(
    { status: ok ? "ok" : "degraded", version: process.env.npm_package_version ?? "0.1.0", checks },
    { status: ok ? 200 : 503 },
  );
}
