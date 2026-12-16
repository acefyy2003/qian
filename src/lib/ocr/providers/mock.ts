import { createHash } from "node:crypto";
import type { OcrInput, OcrProvider, OcrRawResult } from "../types";

/**
 * 本地开发 / CI 使用的假 OCR。
 * - 上传 .json 且包含 fields/items → 直接当作识别结果（便于写测试与联调前端）；
 * - 上传 .txt / text/plain → 逐行 "key: value" 解析；
 * - 其他二进制 → 基于内容哈希返回一份稳定的样例发票，保证可复现。
 * 目的：不配置任何云厂商密钥也能把「上传 → 结构化 → 导出」全链路跑通。
 */
export class MockOcrProvider implements OcrProvider {
  readonly name = "mock";

  async recognize(input: OcrInput): Promise<OcrRawResult> {
    const text = safeDecode(input.bytes);

    if (text && (input.mime.includes("json") || input.fileName?.endsWith(".json"))) {
      const parsed = tryJson(text) as { fields?: Record<string, string>; items?: Record<string, string>[] } | null;
      if (parsed?.fields) {
        return {
          provider: this.name,
          docType: "vat_invoice",
          fields: parsed.fields,
          items: parsed.items ?? [],
          text,
          confidence: 95,
          costMicros: 0,
          raw: parsed,
        };
      }
    }

    if (text && /^[\w_]+:\s*.+$/m.test(text)) {
      const fields: Record<string, string> = {};
      for (const line of text.split(/\r?\n/)) {
        const m = line.match(/^\s*([\w_]+):\s*(.+?)\s*$/);
        if (m) fields[m[1]] = m[2];
      }
      return {
        provider: this.name,
        docType: "vat_invoice",
        fields,
        items: [],
        text,
        confidence: 88,
        costMicros: 0,
        raw: { fields },
      };
    }

    const digest = createHash("sha256").update(input.bytes).digest("hex");
    const seq = parseInt(digest.slice(0, 6), 16) % 900000;

    return {
      provider: this.name,
      docType: "vat_invoice",
      fields: {
        invoice_type: "增值税电子普通发票",
        invoice_code: "044031900111",
        invoice_number: String(28800000 + seq),
        issue_date: "2026-05-18",
        seller_name: "深圳市云图科技有限公司",
        seller_tax_id: "91440300MA5F8XYZ12",
        buyer_name: "杭州示例网络有限公司",
        buyer_tax_id: "91330100MA27XW1234",
        amount_excl_tax: "1,013.27",
        tax_amount: "131.73",
        total_amount: "￥1,145.00",
        currency: "CNY",
      },
      items: [
        {
          name: "SaaS 订阅服务费",
          spec: "年度",
          unit: "项",
          quantity: "1",
          unit_price: "943.40",
          amount: "943.40",
          tax_rate: "6%",
        },
        {
          name: "技术支持服务费",
          spec: "-",
          unit: "项",
          quantity: "1",
          unit_price: "69.87",
          amount: "69.87",
          tax_rate: "6%",
        },
      ],
      text: "[mock] 上传内容未包含可解析文本，返回固定样例发票",
      confidence: 92,
      costMicros: 0,
      raw: { mock: true, sha256: digest },
    };
  }
}

function safeDecode(bytes: Uint8Array): string | null {
  if (bytes.length > 512 * 1024) return null;
  try {
    const s = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
    // 二进制里常有大量控制字符，简单过滤掉明显不是文本的内容
    return /[\u0000-\u0008\u000e-\u001f]/.test(s) ? null : s;
  } catch {
    return null;
  }
}

function tryJson(text: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}
