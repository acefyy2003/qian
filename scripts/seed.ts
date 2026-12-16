/**
 * 创建一个演示用户 + API Key（用于本地联调 /v1/extract）。
 * 用法：pnpm db:seed
 * 注意：仅在本地或测试库执行；生产请走后台/人工流程，避免把 Key 打到日志。
 */
import "dotenv/config";
import { randomBytes } from "node:crypto";
import { eq } from "drizzle-orm";
import { getDb } from "../src/lib/db";
import { apiKeys, users } from "../src/lib/db/schema";
import { generateApiKey } from "../src/lib/auth/api-key";
import { PLANS } from "../src/lib/billing/plans";

async function main() {
  const email = (process.env.SEED_EMAIL ?? "demo@qian.local").toLowerCase();
  const db = await getDb();

  const existing = await db.select().from(users).where(eq(users.email, email)).limit(1);
  let userId = existing[0]?.id;

  if (!userId) {
    const [created] = await db
      .insert(users)
      .values({
        email,
        plan: "pro",
        planCredits: PLANS.pro.monthlyCredits,
        lastGrantAt: new Date(),
      })
      .returning({ id: users.id });
    userId = created.id;
    console.log(`✓ 已创建用户 ${email}（plan=pro, credits=${PLANS.pro.monthlyCredits}）`);
  } else {
    console.log(`· 用户已存在 ${email}`);
  }

  const key = generateApiKey("live");
  await db.insert(apiKeys).values({
    userId,
    name: `seed-${randomBytes(3).toString("hex")}`,
    prefix: key.prefix,
    hash: key.hash,
  });

  console.log("\nAPI Key（只显示一次，请自行保存）：\n");
  console.log(`  ${key.plain}\n`);
  console.log("试用：");
  console.log(`  curl -s -X POST http://localhost:3000/v1/extract \\`);
  console.log(`    -H "Authorization: Bearer ${key.plain}" \\`);
  console.log(`    -F "file=@./fixtures/invoice-demo.json"`);
}

main().catch((err) => {
  console.error("✗ seed 失败:", err);
  process.exit(1);
});
