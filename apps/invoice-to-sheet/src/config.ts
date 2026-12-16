/** 构建期注入的公开配置。注意：VITE_* 会被打包进前端，绝不能放私钥或任何密钥。 */
export const appConfig = {
  /** Ed25519 公钥（hex 或 base64url），留空则 Pro 功能关闭 */
  licensePublicKey: (import.meta.env.VITE_LICENSE_PUBKEY ?? '').trim(),
  /** 爱发电商品页链接，仅用于展示跳转 */
  proUrl: (import.meta.env.VITE_PRO_URL ?? '').trim(),
  sku: 'invoice-pro',
};
