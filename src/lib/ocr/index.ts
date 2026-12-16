import { env } from "@/lib/env";
import { log } from "@/lib/logger";
import { AliyunOcrProvider } from "./providers/aliyun";
import { MockOcrProvider } from "./providers/mock";
import { TencentOcrProvider } from "./providers/tencent";
import type { OcrInput, OcrProvider, OcrRawResult } from "./types";

const registry: Record<string, () => OcrProvider> = {
  mock: () => new MockOcrProvider(),
  aliyun: () => new AliyunOcrProvider(),
  tencent: () => new TencentOcrProvider(),
};

export function getProvider(name: string): OcrProvider {
  const factory = registry[name];
  if (!factory) throw new Error(`未知的 OCR_PROVIDER: ${name}`);
  return factory();
}

/** 主供应商失败时按顺序降级；mock 不参与生产降级（避免静默返回假数据）。 */
export function providerChain(): OcrProvider[] {
  const primary = env().OCR_PROVIDER;
  if (primary === "mock") return [new MockOcrProvider()];

  const chain: OcrProvider[] = [getProvider(primary)];
  const others = ["aliyun", "tencent"].filter((n) => n !== primary);
  for (const name of others) {
    const configured =
      name === "aliyun"
        ? Boolean(env().ALIYUN_ACCESS_KEY_ID && env().ALIYUN_ACCESS_KEY_SECRET)
        : Boolean(env().TENCENT_SECRET_ID && env().TENCENT_SECRET_KEY);
    if (configured) chain.push(getProvider(name));
  }
  return chain;
}

export async function recognizeWithFallback(input: OcrInput): Promise<OcrRawResult> {
  const chain = providerChain();
  let lastError: unknown;
  for (const provider of chain) {
    const started = Date.now();
    try {
      const result = await provider.recognize(input);
      log.info("ocr.ok", { provider: provider.name, ms: Date.now() - started, mime: input.mime });
      return result;
    } catch (err) {
      lastError = err;
      log.warn("ocr.failed", {
        provider: provider.name,
        ms: Date.now() - started,
        error: err instanceof Error ? err.message : String(err),
      });
    }
  }
  throw lastError ?? new Error("没有可用的 OCR 供应商");
}

export * from "./types";
