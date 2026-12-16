import type { PgDatabase } from "drizzle-orm/pg-core";
import * as schema from "./schema";

/**
 * 统一 Db 类型。生产用 postgres-js（Neon/Supabase/RDS），
 * 本地/CI 无 DATABASE_URL 时自动退回 PGlite（WASM 版 Postgres，同一套 SQL 方言）。
 */
export type Db = PgDatabase<never, typeof schema, Record<string, never>>;

type GlobalCache = { __qianDbPromise?: Promise<Db> };
const g = globalThis as unknown as GlobalCache;

async function connect(): Promise<Db> {
  const url = process.env.DATABASE_URL?.trim();
  if (url) {
    const [{ drizzle }, { default: postgres }] = await Promise.all([
      import("drizzle-orm/postgres-js"),
      import("postgres"),
    ]);
    const client = postgres(url, {
      max: 5,
      idle_timeout: 20,
      // Neon / Supabase 连接池模式下必须关闭 prepared statements
      prepare: false,
    });
    return drizzle(client, { schema }) as unknown as Db;
  }

  const [{ PGlite }, { drizzle }] = await Promise.all([
    import("@electric-sql/pglite"),
    import("drizzle-orm/pglite"),
  ]);
  const dataDir = process.env.PGLITE_DIR?.trim() || ".data/pglite";
  const client = new PGlite(dataDir);
  return drizzle(client, { schema }) as unknown as Db;
}

export function getDb(): Promise<Db> {
  if (!g.__qianDbPromise) g.__qianDbPromise = connect();
  return g.__qianDbPromise;
}
