import { verifyAsync } from '@noble/ed25519';

/**
 * 离线 License 码格式：
 *   QIAN1.<base64url(payload JSON)>.<base64url(Ed25519 签名)>
 * 签名对象是「base64url(payload JSON)」这段字符串本身，避免 JSON 序列化顺序带来的歧义。
 * 校验完全在浏览器本地完成，不请求任何服务器。
 */
export const LICENSE_PREFIX = 'QIAN1';

export interface LicensePayload {
  /** 载荷版本 */
  v: number;
  /** 商品标识，例如 invoice-pro */
  sku: string;
  /** 授权编号（爱发电订单号/自定义编号），仅用于对账 */
  lic: string;
  /** 签发日期 YYYY-MM-DD */
  iat: string;
  /** 到期日期 YYYY-MM-DD；null/缺省表示永久 */
  exp?: string | null;
  note?: string;
}

export interface LicenseCheck {
  ok: boolean;
  payload?: LicensePayload;
  reason?: string;
}

const encoder = new TextEncoder();
const decoder = new TextDecoder();

export function decodeBase64Url(input: string): Uint8Array {
  const normalized = input.replace(/-/g, '+').replace(/_/g, '/');
  const padded = normalized.padEnd(Math.ceil(normalized.length / 4) * 4, '=');
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

export function encodeBase64Url(bytes: Uint8Array): string {
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/** 公钥支持 64 位 hex 或 43 位 base64url 两种写法。 */
export function decodePublicKey(raw: string): Uint8Array | undefined {
  const trimmed = raw.trim();
  if (/^[0-9a-fA-F]{64}$/.test(trimmed)) {
    const bytes = new Uint8Array(32);
    for (let i = 0; i < 32; i += 1) bytes[i] = Number.parseInt(trimmed.slice(i * 2, i * 2 + 2), 16);
    return bytes;
  }
  if (/^[A-Za-z0-9_-]{43}=?$/.test(trimmed)) {
    const bytes = decodeBase64Url(trimmed);
    return bytes.length === 32 ? bytes : undefined;
  }
  return undefined;
}

function isPayload(value: unknown): value is LicensePayload {
  if (typeof value !== 'object' || value === null) return false;
  const record = value as Record<string, unknown>;
  return (
    typeof record.v === 'number' &&
    record.v === 1 &&
    typeof record.sku === 'string' &&
    record.sku.length > 0 &&
    typeof record.lic === 'string' &&
    record.lic.length > 0 &&
    typeof record.iat === 'string'
  );
}

/** 到期日当天 23:59:59（北京时间）之前仍有效。 */
function isExpired(exp: string | null | undefined, now: Date): boolean {
  if (!exp) return false;
  const end = new Date(`${exp}T23:59:59+08:00`);
  if (Number.isNaN(end.getTime())) return true;
  return now.getTime() > end.getTime();
}

export async function verifyLicense(
  code: string,
  publicKeyRaw: string,
  now: Date = new Date(),
): Promise<LicenseCheck> {
  const compactCode = code.replace(/\s+/g, '');
  if (!compactCode) return { ok: false, reason: 'License 码为空' };

  const parts = compactCode.split('.');
  if (parts.length !== 3) return { ok: false, reason: 'License 码格式不正确（应为 3 段）' };
  const [prefix, payloadPart, signaturePart] = parts;
  if (prefix !== LICENSE_PREFIX) return { ok: false, reason: `License 前缀不是 ${LICENSE_PREFIX}` };
  if (!payloadPart || !signaturePart) return { ok: false, reason: 'License 码不完整' };

  const publicKey = decodePublicKey(publicKeyRaw);
  if (!publicKey) return { ok: false, reason: '站点未配置有效的公钥，Pro 校验不可用' };

  let payload: unknown;
  try {
    payload = JSON.parse(decoder.decode(decodeBase64Url(payloadPart)));
  } catch {
    return { ok: false, reason: 'License 载荷无法解析' };
  }
  if (!isPayload(payload)) return { ok: false, reason: 'License 载荷字段不完整' };

  const signature = decodeBase64Url(signaturePart);
  if (signature.length !== 64) return { ok: false, reason: '签名长度不正确' };

  let valid = false;
  try {
    valid = await verifyAsync(signature, encoder.encode(payloadPart), publicKey);
  } catch {
    return { ok: false, reason: '签名校验失败' };
  }
  if (!valid) return { ok: false, reason: '签名校验失败：License 码可能被修改' };

  if (isExpired(payload.exp, now)) return { ok: false, payload, reason: 'License 已过期' };

  const issued = new Date(`${payload.iat}T00:00:00+08:00`);
  if (Number.isNaN(issued.getTime())) return { ok: false, payload, reason: '签发日期格式不正确' };
  if (issued.getTime() > now.getTime() + 2 * 24 * 3600 * 1000) {
    return { ok: false, payload, reason: '签发日期晚于当前时间，请检查系统时间' };
  }

  return { ok: true, payload };
}
