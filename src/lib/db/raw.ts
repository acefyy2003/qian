import type { SQL } from "drizzle-orm";
import type { Db } from "@/lib/db";

/** drizzle 的 execute 在不同驱动下返回结构不同，统一取 rows。 */
export async function queryRows<T>(db: Db, query: SQL): Promise<T[]> {
  const res = (await db.execute(query)) as unknown as { rows?: T[] } | T[];
  return Array.isArray(res) ? res : (res.rows ?? []);
}
