import { createHmac, randomUUID } from "node:crypto";
import { env } from "@/lib/env";
import {
  OcrError,
  findInvoiceNode,
  pick,
  type OcrInput,
  type OcrItem,
  type OcrProvider,
  type OcrRawResult,
} from "../types";

/**
 * 阿里云 OCR（ocr-api / 2021-07-07）发票识别适配器。
 * 用 RPC 签名（HMAC-SHA1）+ fetch 直连，不引入官方 SDK（省依赖、冷启动更快）。
 * 文档：https://help.aliyun.com/zh/ocr/developer-reference/api-ocr-api-2021-07-07-recognizeinvoice
 *
 * 注意：签名实现按官方规范编写，但本仓库未持有真实 AccessKey 做线上验证；
 * 上线前需用测试 key 跑 `pnpm smoke` 验证一次（见 docs/ops.md）。
 */
export class AliyunOcrProvider implements OcrProvider {
  readonly name = "aliyun";

  async recognize(input: OcrInput): Promise<OcrRawResult> {
    const e = env();
    if (!e.ALIYUN_ACCESS_KEY_ID || !e.ALIYUN_ACCESS_KEY_SECRET) {
      throw new OcrError(this.name, "not_configured", "缺少 ALIYUN_ACCESS_KEY_ID/SECRET");
    }

    const action = "RecognizeInvoice";
    const url = buildSignedUrl({
      endpoint: e.ALIYUN_OCR_ENDPOINT,
      action,
      accessKeyId: e.ALIYUN_ACCESS_KEY_ID,
      accessKeySecret: e.ALIYUN_ACCESS_KEY_SECRET,
    });

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), e.OCR_TIMEOUT_MS);
    let payload: unknown;
    try {
      const res = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": input.mime, "Content-Length": String(input.bytes.length) },
        body: input.bytes as unknown as BodyInit,
        signal: controller.signal,
      });
      const bodyText = await res.text();
      if (!res.ok) {
        throw new OcrError(this.name, `http_${res.status}`, `阿里云 OCR 返回 ${res.status}: ${bodyText.slice(0, 300)}`);
      }
      payload = JSON.parse(bodyText);
    } catch (err) {
      if (err instanceof OcrError) throw err;
      throw new OcrError(this.name, "network_error", "调用阿里云 OCR 失败", err);
    } finally {
      clearTimeout(timer);
    }

    const node = findInvoiceNode(payload) ?? {};
    const details = (node.details ?? node.Details ?? node.invoiceDetails ?? []) as unknown;

    return {
      provider: this.name,
      docType: "vat_invoice",
      fields: {
        invoice_type: pick(node, ["invoiceType", "title", "invoiceName"]),
        invoice_code: pick(node, ["invoiceCode", "code"]),
        invoice_number: pick(node, ["invoiceNumber", "number", "invoiceNo"]),
        issue_date: pick(node, ["invoiceDate", "date", "issueDate"]),
        seller_name: pick(node, ["payeeName", "sellerName", "salerName"]),
        seller_tax_id: pick(node, ["payeeRegisterNo", "sellerRegisterNo", "payeeTaxNo"]),
        buyer_name: pick(node, ["payerName", "buyerName", "purchaserName"]),
        buyer_tax_id: pick(node, ["payerRegisterNo", "buyerRegisterNo", "payerTaxNo"]),
        amount_excl_tax: pick(node, ["sumAmount", "totalAmountWithoutTax", "amountWithoutTax"]),
        tax_amount: pick(node, ["totalTax", "taxAmount", "sumTax"]),
        total_amount: pick(node, ["invoiceAmount", "totalAmount", "amountWithTax"]),
        currency: pick(node, ["currency", "currencyCode"]) ?? "CNY",
      },
      items: Array.isArray(details)
        ? details.map((d): OcrItem => {
            const item = d as Record<string, unknown>;
            return {
              name: pick(item, ["itemName", "name"]),
              spec: pick(item, ["specification", "spec"]),
              unit: pick(item, ["unit"]),
              quantity: pick(item, ["quantity", "num"]),
              unit_price: pick(item, ["unitPrice", "price"]),
              amount: pick(item, ["itemAmount", "amount"]),
              tax_rate: pick(item, ["taxRate", "rate"]),
            };
          })
        : [],
      confidence: 90,
      costMicros: 55_000,
      raw: payload,
    };
  }
}

interface SignOptions {
  endpoint: string;
  action: string;
  accessKeyId: string;
  accessKeySecret: string;
}

function percentEncode(value: string): string {
  return encodeURIComponent(value)
    .replace(/\+/g, "%20")
    .replace(/\*/g, "%2A")
    .replace(/%7E/g, "~");
}

/** 阿里云 RPC 风格签名（SignatureVersion 1.0） */
export function buildSignedUrl(opts: SignOptions, now: Date = new Date()): string {
  const params: Record<string, string> = {
    AccessKeyId: opts.accessKeyId,
    Action: opts.action,
    Format: "JSON",
    SignatureMethod: "HMAC-SHA1",
    SignatureNonce: randomUUID(),
    SignatureVersion: "1.0",
    Timestamp: now.toISOString().replace(/\.\d{3}Z$/, "Z"),
    Version: "2021-07-07",
  };

  const canonicalized = Object.keys(params)
    .sort()
    .map((k) => `${percentEncode(k)}=${percentEncode(params[k])}`)
    .join("&");

  const stringToSign = `POST&${percentEncode("/")}&${percentEncode(canonicalized)}`;
  const signature = createHmac("sha1", `${opts.accessKeySecret}&`)
    .update(stringToSign, "utf8")
    .digest("base64");

  return `https://${opts.endpoint}/?Signature=${percentEncode(signature)}&${canonicalized}`;
}
