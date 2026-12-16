import { ApiError } from "@/lib/http";
import { fetchRemoteFile, guessMime } from "./input";
import type { ExtractInputFile } from "@/lib/extract/pipeline";

const MAX_JSON_B64 = 14 * 1024 * 1024; // 约 10MB 二进制

/**
 * 支持两种请求形态（同一个 endpoint）：
 * 1. multipart/form-data: 字段 file（推荐，浏览器直传）
 * 2. application/json: { file_url } 或 { file_base64, mime }
 */
export async function readExtractRequest(req: Request): Promise<ExtractInputFile> {
  const contentType = (req.headers.get("content-type") ?? "").toLowerCase();

  if (contentType.includes("multipart/form-data")) {
    const form = await req.formData().catch(() => null);
    if (!form) throw new ApiError("bad_request", "无法解析 multipart 表单");
    const file = form.get("file");
    if (!file || typeof file === "string") throw new ApiError("bad_request", "缺少 file 字段");
    const bytes = new Uint8Array(await file.arrayBuffer());
    const mime = (file.type || guessMime(file.name)).toLowerCase();
    return { bytes, mime, name: file.name || "upload" };
  }

  if (contentType.includes("application/json")) {
    const body = (await req.json().catch(() => null)) as
      | { file_url?: string; file_base64?: string; mime?: string; filename?: string }
      | null;
    if (!body) throw new ApiError("bad_request", "请求体不是合法 JSON");

    if (body.file_url) return fetchRemoteFile(body.file_url);

    if (body.file_base64) {
      if (body.file_base64.length > MAX_JSON_B64) throw new ApiError("payload_too_large", "file_base64 过大");
      const base64 = body.file_base64.replace(/^data:[^;]+;base64,/, "");
      const bytes = new Uint8Array(Buffer.from(base64, "base64"));
      const mime = (body.mime ?? guessMime(body.filename ?? "")).toLowerCase();
      return { bytes, mime, name: body.filename ?? "upload" };
    }

    throw new ApiError("bad_request", "请提供 file（multipart）、file_url 或 file_base64");
  }

  throw new ApiError(
    "bad_request",
    "Content-Type 需为 multipart/form-data 或 application/json",
  );
}
