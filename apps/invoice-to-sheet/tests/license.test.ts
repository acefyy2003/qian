import { generateKeyPairSync, sign, type KeyObject } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { decodePublicKey, verifyLicense } from '../src/license/verify';

interface KeyPair {
  privateKey: KeyObject;
  publicKeyHex: string;
  publicKeyBase64Url: string;
}

function createKeyPair(): KeyPair {
  const { privateKey, publicKey } = generateKeyPairSync('ed25519');
  const raw = publicKey.export({ type: 'spki', format: 'der' }).subarray(-32);
  return {
    privateKey,
    publicKeyHex: raw.toString('hex'),
    publicKeyBase64Url: raw.toString('base64url'),
  };
}

function issue(privateKey: KeyObject, payload: Record<string, unknown>): string {
  const payloadPart = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const signature = sign(null, Buffer.from(payloadPart, 'utf8'), privateKey);
  return `QIAN1.${payloadPart}.${signature.toString('base64url')}`;
}

const NOW = new Date('2026-12-16T12:00:00+08:00');

describe('离线 License 校验', () => {
  const keys = createKeyPair();
  const base = { v: 1, sku: 'invoice-pro', lic: 'AFD-2026-0001', iat: '2026-12-01' };

  it('有效签名 + 未过期 → 通过', async () => {
    const code = issue(keys.privateKey, { ...base, exp: '2027-12-01' });
    const result = await verifyLicense(code, keys.publicKeyHex, NOW);
    expect(result.ok).toBe(true);
    expect(result.payload?.lic).toBe('AFD-2026-0001');
  });

  it('永久 License（exp 为 null）→ 通过', async () => {
    const code = issue(keys.privateKey, { ...base, exp: null });
    const result = await verifyLicense(code, keys.publicKeyHex, NOW);
    expect(result.ok).toBe(true);
  });

  it('base64url 公钥写法同样可用', async () => {
    const code = issue(keys.privateKey, { ...base, exp: '2027-01-01' });
    const result = await verifyLicense(code, keys.publicKeyBase64Url, NOW);
    expect(result.ok).toBe(true);
  });

  it('篡改载荷 → 签名校验失败', async () => {
    const code = issue(keys.privateKey, { ...base, exp: '2027-01-01' });
    const [prefix, payloadPart, signaturePart] = code.split('.');
    const tampered = Buffer.from(
      JSON.stringify({ ...base, lic: 'HACKED', exp: '2099-01-01' }),
      'utf8',
    ).toString('base64url');
    const result = await verifyLicense(`${prefix}.${tampered}.${signaturePart}`, keys.publicKeyHex, NOW);
    expect(result.ok).toBe(false);
    expect(result.reason).toContain('签名');
    expect(payloadPart).not.toBe(tampered);
  });

  it('已过期 → 拒绝', async () => {
    const code = issue(keys.privateKey, { ...base, exp: '2026-12-15' });
    const result = await verifyLicense(code, keys.publicKeyHex, NOW);
    expect(result.ok).toBe(false);
    expect(result.reason).toContain('过期');
  });

  it('到期日当天仍然有效', async () => {
    const code = issue(keys.privateKey, { ...base, exp: '2026-12-16' });
    const result = await verifyLicense(code, keys.publicKeyHex, NOW);
    expect(result.ok).toBe(true);
  });

  it('换了另一把公钥 → 拒绝', async () => {
    const other = createKeyPair();
    const code = issue(keys.privateKey, { ...base, exp: '2027-01-01' });
    const result = await verifyLicense(code, other.publicKeyHex, NOW);
    expect(result.ok).toBe(false);
  });

  it('格式错误 / 未配置公钥 → 给出明确原因', async () => {
    expect((await verifyLicense('not-a-license', keys.publicKeyHex, NOW)).ok).toBe(false);
    const code = issue(keys.privateKey, { ...base, exp: '2027-01-01' });
    const noKey = await verifyLicense(code, '', NOW);
    expect(noKey.ok).toBe(false);
    expect(noKey.reason).toContain('公钥');
  });

  it('decodePublicKey 兼容两种写法，拒绝非法输入', () => {
    expect(decodePublicKey(keys.publicKeyHex)?.length).toBe(32);
    expect(decodePublicKey(keys.publicKeyBase64Url)?.length).toBe(32);
    expect(decodePublicKey('abc')).toBeUndefined();
  });
});
