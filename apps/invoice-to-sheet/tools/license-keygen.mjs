// 离线 License 工具：生成密钥对、签发 License 码、校验 License 码。
//
//   生成密钥对（私钥只落在本机 .keys/，已被 .gitignore 忽略，绝不进仓库）
//     node tools/license-keygen.mjs init
//
//   签发一个一年期 License
//     node tools/license-keygen.mjs issue --lic AFD-2026-0001 --days 365
//
//   签发永久 License
//     node tools/license-keygen.mjs issue --lic AFD-2026-0002 --permanent
//
//   校验
//     node tools/license-keygen.mjs verify "QIAN1.xxx.yyy"
import { createPrivateKey, createPublicKey, generateKeyPairSync, sign, verify } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const keyDir = join(root, '.keys');
const privatePath = join(keyDir, 'qian-license-private.pem');
const publicPath = join(keyDir, 'qian-license-public.txt');

const [command, ...rest] = process.argv.slice(2);

function flag(name) {
  const index = rest.indexOf(`--${name}`);
  return index >= 0 ? rest[index + 1] : undefined;
}

function has(name) {
  return rest.includes(`--${name}`);
}

function localDate(date = new Date()) {
  const shifted = new Date(date.getTime() - date.getTimezoneOffset() * 60000);
  return shifted.toISOString().slice(0, 10);
}

function requirePrivateKey() {
  if (!existsSync(privatePath)) {
    console.error('未找到私钥 .keys/qian-license-private.pem，请先执行：node tools/license-keygen.mjs init');
    process.exit(1);
  }
  return readFileSync(privatePath, 'utf8');
}

function readPublicKeyHex() {
  if (!existsSync(publicPath)) {
    console.error('未找到公钥 .keys/qian-license-public.txt，请先执行 init');
    process.exit(1);
  }
  return readFileSync(publicPath, 'utf8').trim();
}

if (command === 'init') {
  if (existsSync(privatePath) && !has('force')) {
    console.error('私钥已存在，拒绝覆盖。如确认要重新生成，请加 --force（旧 License 将全部失效）。');
    process.exit(1);
  }
  const { privateKey, publicKey } = generateKeyPairSync('ed25519');
  mkdirSync(keyDir, { recursive: true });
  writeFileSync(privatePath, privateKey.export({ type: 'pkcs8', format: 'pem' }), { mode: 0o600 });

  // SPKI DER 的最后 32 字节就是 Ed25519 原始公钥
  const raw = publicKey.export({ type: 'spki', format: 'der' }).subarray(-32);
  const hex = raw.toString('hex');
  const base64url = raw.toString('base64url');
  writeFileSync(publicPath, `${hex}\n`);

  console.log('已生成 Ed25519 密钥对：');
  console.log(`  私钥  ${privatePath}   ← 仅保存在本机，已 gitignore，不要上传/提交/发给任何人`);
  console.log(`  公钥  ${publicPath}`);
  console.log('');
  console.log('把公钥填到构建环境（Cloudflare Pages 的 VITE_LICENSE_PUBKEY 或本地 .env.local）：');
  console.log(`  VITE_LICENSE_PUBKEY=${hex}`);
  console.log(`  （base64url 写法亦可：${base64url}）`);
} else if (command === 'issue') {
  const lic = flag('lic');
  if (!lic) {
    console.error('缺少 --lic（授权编号/爱发电订单号）');
    process.exit(1);
  }
  const sku = flag('sku') ?? 'invoice-pro';
  const iat = flag('iat') ?? localDate();
  let exp = has('permanent') ? null : (flag('exp') ?? null);
  if (!has('permanent') && !exp) {
    const days = Number(flag('days') ?? 365);
    if (!Number.isFinite(days) || days <= 0) {
      console.error('--days 必须是正数');
      process.exit(1);
    }
    exp = localDate(new Date(Date.now() + days * 86400000));
  }
  const note = flag('note');

  const payload = { v: 1, sku, lic, iat, exp, ...(note ? { note } : {}) };
  const payloadPart = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const signature = sign(null, Buffer.from(payloadPart, 'utf8'), createPrivateKey(requirePrivateKey()));

  console.log('License 码（整段复制发给买家，仅一行）：');
  console.log(`QIAN1.${payloadPart}.${signature.toString('base64url')}`);
  console.log('');
  console.log(`载荷：${JSON.stringify(payload)}`);
} else if (command === 'verify') {
  const code = rest.find((arg) => !arg.startsWith('--'));
  if (!code) {
    console.error('用法：node tools/license-keygen.mjs verify "QIAN1.xxx.yyy"');
    process.exit(1);
  }
  const [prefix, payloadPart, signaturePart] = code.trim().split('.');
  if (prefix !== 'QIAN1' || !payloadPart || !signaturePart) {
    console.error('格式不正确');
    process.exit(1);
  }
  const publicKey = createPublicKey({
    key: Buffer.concat([
      // Ed25519 SubjectPublicKeyInfo 前缀 + 原始公钥
      Buffer.from('302a300506032b6570032100', 'hex'),
      Buffer.from(readPublicKeyHex(), 'hex'),
    ]),
    format: 'der',
    type: 'spki',
  });
  const ok = verify(
    null,
    Buffer.from(payloadPart, 'utf8'),
    publicKey,
    Buffer.from(signaturePart, 'base64url'),
  );
  const payload = JSON.parse(Buffer.from(payloadPart, 'base64url').toString('utf8'));
  console.log(ok ? '签名有效 ✅' : '签名无效 ❌');
  console.log(JSON.stringify(payload, null, 2));
  process.exit(ok ? 0 : 1);
} else {
  console.log(`用法：
  node tools/license-keygen.mjs init [--force]
  node tools/license-keygen.mjs issue --lic <编号> [--days 365 | --exp 2027-01-31 | --permanent] [--note 备注]
  node tools/license-keygen.mjs verify "<License 码>"`);
}
