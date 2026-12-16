import { defineConfig } from "drizzle-kit";

export default defineConfig({
  schema: "./src/lib/db/schema.ts",
  out: "./drizzle",
  dialect: "postgresql",
  dbCredentials: {
    // 仅 db:generate / db:push 需要；本地默认使用 PGlite 时无需连接
    url: process.env.DATABASE_URL ?? "postgres://localhost:5432/qian",
  },
  strict: true,
  verbose: true,
});
