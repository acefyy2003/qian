import { lookup } from "node:dns/promises";
import { isIP } from "node:net";
import { ApiError } from "@/lib/http";

const MAX_FETCH_BYTES = 10 * 1024 * 1024;

function isPrivateAddress(ip: string): boolean {
  if (ip === "::1" || ip === "0.0.0.0") return true;
  if (ip.startsWith("127.") || ip.startsWith("10.") || ip.startsWith("192.168.")) return true;
  if (ip.startsWith("169.254.")) return true;
  const m = ip.match(/^172\.(\d{1,3})\./);
  if (m) {
    const second = Number(m[1]);
    if (second >= 16 && second <= 31) return true;
  }
  if (ip.startsWith("fc00:") || ip.startsWith("fd00:") || ip.startsWith("fe80:")) return true;
  return false;
}

/**
 * 拉取远端文件。为防 SSRF：只允许 https、禁止私有网段（含 DNS 解析后的 IP）、
 * 限制 10MB 与 10s 超时。file_url 只是方便集成，主要集成方式仍是直接上传。
 */
export async function fetchRemoteFile(rawUrl: string): Promise<{ bytes: Uint8Array; mime: string; name: string }> {
  let url: URL;
  try {
    url = new URL(rawUrl);
  } catch {
    throw new ApiError("bad_request", "file_url 不是合法 URL");
  }
  if (url.protocol !== "https:") throw new ApiError("bad_request", "file_url 必须是 https");

  const host = url.hostname;
  if (isIP(host) && isPrivateAddress(host)) {
    throw new ApiError("forbidden", "file_url 不允许指向内网地址");
  }
  if (!isIP(host)) {
    const resolved = await lookup(host, { all: true }).catch(() => []);
    if (resolved.some((r) => isPrivateAddress(r.address))) {
      throw new ApiError("forbidden", "file_url 解析到内网地址，已拒绝");
    }
  }

  const res = await fetch(url, { signal: AbortSignal.timeout(10_000) }).catch(() => null);
  if (!res || !res.ok) throw new ApiError("bad_request", `下载 file_url 失败（HTTP ${res?.status ?? "network"}）`);

  const len = Number(res.headers.get("content-length") ?? 0);
  if (len > MAX_FETCH_BYTES) throw new ApiError("payload_too_large", "远端文件超过 10MB");

  const buf = new Uint8Array(await res.arrayBuffer());
  if (buf.length > MAX_FETCH_BYTES) throw new ApiError("payload_too_large", "远端文件超过 10MB");

  const mime = (res.headers.get("content-type") ?? "").split(";")[0].trim().toLowerCase();
  return { bytes: buf, mime: mime || guessMime(url.pathname), name: url.pathname.split("/").pop() || "remote" };
}

export function guessMime(name: string): string {
  const lower = name.toLowerCase();
  if (lower.endsWith(".pdf")) return "application/pdf";
  if (lower.endsWith(".png")) return "image/png";
  if (lower.endsWith(".webp")) return "image/webp";
  if (lower.endsWith(".heic")) return "image/heic";
  if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
  return "application/octet-stream";
}
