import { mkdir, readFile, rm, writeFile } from "node:fs/promises";
import path from "node:path";
import { env } from "@/lib/env";

/**
 * 对象存储适配层。
 * 生产：Cloudflare R2（S3 兼容，出网流量免费，成本最低）。
 * 本地：.data/files（无任何云依赖）。
 * 默认策略：处理完立即删除原件（KEEP_ORIGINAL=false），只留结构化结果，降低合规风险。
 */
export interface StoredRef {
  key: string;
  driver: "r2" | "local";
}

const LOCAL_ROOT = path.join(process.cwd(), ".data", "files");

export function storageDriver(): "r2" | "local" {
  const e = env();
  return e.R2_ACCOUNT_ID && e.R2_ACCESS_KEY_ID && e.R2_SECRET_ACCESS_KEY ? "r2" : "local";
}

function assertSafeKey(key: string) {
  if (key.includes("..") || key.startsWith("/")) throw new Error(`非法存储 key: ${key}`);
}

async function r2Client() {
  const [{ S3Client }, e] = await Promise.all([import("@aws-sdk/client-s3"), Promise.resolve(env())]);
  return {
    client: new S3Client({
      region: "auto",
      endpoint: `https://${e.R2_ACCOUNT_ID}.r2.cloudflarestorage.com`,
      credentials: {
        accessKeyId: e.R2_ACCESS_KEY_ID!,
        secretAccessKey: e.R2_SECRET_ACCESS_KEY!,
      },
    }),
    bucket: e.R2_BUCKET,
  };
}

export async function putObject(key: string, bytes: Uint8Array, contentType: string): Promise<StoredRef> {
  assertSafeKey(key);
  if (storageDriver() === "local") {
    const target = path.join(LOCAL_ROOT, key);
    await mkdir(path.dirname(target), { recursive: true });
    await writeFile(target, bytes);
    return { key, driver: "local" };
  }
  const [{ PutObjectCommand }, { client, bucket }] = await Promise.all([import("@aws-sdk/client-s3"), r2Client()]);
  await client.send(
    new PutObjectCommand({ Bucket: bucket, Key: key, Body: bytes, ContentType: contentType }),
  );
  return { key, driver: "r2" };
}

export async function getObject(key: string): Promise<Uint8Array> {
  assertSafeKey(key);
  if (storageDriver() === "local") return new Uint8Array(await readFile(path.join(LOCAL_ROOT, key)));
  const [{ GetObjectCommand }, { client, bucket }] = await Promise.all([import("@aws-sdk/client-s3"), r2Client()]);
  const res = await client.send(new GetObjectCommand({ Bucket: bucket, Key: key }));
  const stream = res.Body as unknown as { transformToByteArray(): Promise<Uint8Array> };
  return stream.transformToByteArray();
}

export async function deleteObject(key: string): Promise<void> {
  assertSafeKey(key);
  if (storageDriver() === "local") {
    await rm(path.join(LOCAL_ROOT, key), { force: true });
    return;
  }
  const [{ DeleteObjectCommand }, { client, bucket }] = await Promise.all([import("@aws-sdk/client-s3"), r2Client()]);
  await client.send(new DeleteObjectCommand({ Bucket: bucket, Key: key }));
}
