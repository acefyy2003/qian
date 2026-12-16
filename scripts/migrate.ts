/**
 * 执行 drizzle 迁移；同时支持生产 Postgres 与本地 PGlite。
 * 用法：pnpm db:migrate
 */
import "dotenv/config";

async function main() {
  const url = process.env.DATABASE_URL?.trim();
  const folder = "drizzle";

  if (url) {
    const [{ default: postgres }, { drizzle }, { migrate }] = await Promise.all([
      import("postgres"),
      import("drizzle-orm/postgres-js"),
      import("drizzle-orm/postgres-js/migrator"),
    ]);
    const client = postgres(url, { max: 1, prepare: false });
    await migrate(drizzle(client) as never, { migrationsFolder: folder });
    await client.end();
    console.log("✓ 迁移完成（postgres）");
  } else {
    const [{ PGlite }, { drizzle }, { migrate }] = await Promise.all([
      import("@electric-sql/pglite"),
      import("drizzle-orm/pglite"),
      import("drizzle-orm/pglite/migrator"),
    ]);
    const client = new PGlite(process.env.PGLITE_DIR?.trim() || ".data/pglite");
    await migrate(drizzle(client) as never, { migrationsFolder: folder });
    await client.close();
    console.log(`✓ 迁移完成（pglite: ${process.env.PGLITE_DIR ?? ".data/pglite"}）`);
  }
}

main().catch((err) => {
  console.error("✗ 迁移失败:", err);
  process.exit(1);
});
