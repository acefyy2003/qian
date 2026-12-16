import type { LicensePayload } from './verify';
import { verifyLicense } from './verify';

const STORAGE_KEY = 'qian.invoice-pro.license.v1';

/** License 码只保存在本机 localStorage，用于下次打开免输入；不含任何文件内容。 */
export function readStoredLicense(): string | undefined {
  try {
    return localStorage.getItem(STORAGE_KEY) ?? undefined;
  } catch {
    return undefined;
  }
}

export function storeLicense(code: string): void {
  try {
    localStorage.setItem(STORAGE_KEY, code);
  } catch {
    // 隐私模式/禁用存储时忽略：本次会话仍然生效。
  }
}

export function clearStoredLicense(): void {
  try {
    localStorage.removeItem(STORAGE_KEY);
  } catch {
    // ignore
  }
}

export interface ProState {
  active: boolean;
  payload?: LicensePayload;
  reason?: string;
}

export async function loadProState(publicKey: string): Promise<ProState> {
  const code = readStoredLicense();
  if (!code) return { active: false };
  const result = await verifyLicense(code, publicKey);
  return result.ok
    ? { active: true, payload: result.payload }
    : { active: false, payload: result.payload, reason: result.reason };
}
