import { createHash, createHmac } from "node:crypto";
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

const HOST = "ocr.tencentcloudapi.com";
const SERVICE = "ocr";
const VERSION = "2018-11-19";
const ACTION = "RecognizeGeneralInvoice";

/**
 * 腾讯云 OCR 通用票据识别适配器（TC3-HMAC-SHA256 签名，fetch 直连）。
 * 文档：https://cloud.tencent.com/document/api/866/90802
 * 与阿里云适配器一样，签名按官方规范实现，但需用真实密钥跑一次线上冒烟才算验证通过。
 */
export class TencentOcrProvider implements OcrProvider {
  readonly name = "tencent";

  async recognize(input: OcrInput): Promise<OcrRawResult> {
    const e = env();
    if (!e.TENCENT_SECRET_ID || !e.TENCENT_SECRET_KEY) {
      throw new OcrError(this.name, "not_configured", "缺少 TENCENT_SECRET_ID/SECRET_KEY");
    }

    const payload = JSON.stringify({
      ImageBase64: Buffer.from(input.bytes).toString("base64"),
      EnableMultiplePage: input.mime === "application/pdf",
      InvoiceType: 0,
    });

    const now = Math.floor(Date.now() / 1000);
    const date = new Date(now * 1000).toISOString().slice(0, 10);
    const contentType = "application/json; charset=utf-8";
    const canonicalRequest = [
      "POST",
      "/",
      "",
      `content-type:${contentType}`,
      `host:${HOST}`,
      "",
      "content-type;host",
      createHash("sha256").update(payload, "utf8").digest("hex"),
    ].join("\n");

    const credentialScope = `${date}/${SERVICE}/tc3_request`;
    const stringToSign = [
      "TC3-HMAC-SHA256",
      String(now),
      credentialScope,
      createHash("sha256").update(canonicalRequest, "utf8").digest("hex"),
    ].join("\n");

    const secretDate = createHmac("sha256", `TC3${e.TENCENT_SECRET_KEY}`).update(date).digest();
    const secretService = createHmac("sha256", secretDate).update(SERVICE).digest();
    const secretSigning = createHmac("sha256", secretService).update("tc3_request").digest();
    const signature = createHmac("sha256", secretSigning).update(stringToSign).digest("hex");

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), e.OCR_TIMEOUT_MS);
    let body: { Response?: Record<string, unknown> };
    try {
      const res = await fetch(`https://${HOST}`, {
        method: "POST",
        headers: {
          Authorization: `TC3-HMAC-SHA256 Credential=${e.TENCENT_SECRET_ID}/${credentialScope}, SignedHeaders=content-type;host, Signature=${signature}`,
          "Content-Type": contentType,
          Host: HOST,
          "X-TC-Action": ACTION,
          "X-TC-Version": VERSION,
          "X-TC-Timestamp": String(now),
          "X-TC-Region": e.TENCENT_REGION,
        },
        body: payload,
        signal: controller.signal,
      });
      const text = await res.text();
      if (!res.ok) {
        throw new OcrError(this.name, `http_${res.status}`, `腾讯云 OCR 返回 ${res.status}: ${text.slice(0, 300)}`);
      }
      body = JSON.parse(text);
    } catch (err) {
      if (err instanceof OcrError) throw err;
      throw new OcrError(this.name, "network_error", "调用腾讯云 OCR 失败", err);
    } finally {
      clearTimeout(timer);
    }

    const response = body.Response ?? {};
    if (response.Error) {
      const e2 = response.Error as { Code?: string; Message?: string };
      throw new OcrError(this.name, e2.Code ?? "provider_error", e2.Message ?? "腾讯云 OCR 返回错误");
    }

    const node = findInvoiceNode(response) ?? {};
    const items = (node.Items ?? node.items ?? []) as unknown;

    return {
      provider: this.name,
      docType: "vat_invoice",
      fields: {
        invoice_type: pick(node, ["Title", "InvoiceType", "Type"]),
        invoice_code: pick(node, ["Code", "InvoiceCode"]),
        invoice_number: pick(node, ["Number", "InvoiceNumber", "No"]),
        issue_date: pick(node, ["Date", "InvoiceDate"]),
        seller_name: pick(node, ["Seller", "SellerName"]),
        seller_tax_id: pick(node, ["SellerTaxCode", "SellerTaxID"]),
        buyer_name: pick(node, ["Buyer", "BuyerName"]),
        buyer_tax_id: pick(node, ["BuyerTaxCode", "BuyerTaxID"]),
        amount_excl_tax: pick(node, ["PretaxAmount", "TotalWithoutTax"]),
        tax_amount: pick(node, ["Tax", "TaxAmount"]),
        total_amount: pick(node, ["Total", "TotalAmount", "AmountWithTax"]),
        currency: "CNY",
      },
      items: Array.isArray(items)
        ? items.map((d): OcrItem => {
            const item = d as Record<string, unknown>;
            return {
              name: pick(item, ["Name", "ItemName"]),
              spec: pick(item, ["Spec", "Specification"]),
              unit: pick(item, ["Unit"]),
              quantity: pick(item, ["Quantity", "Num"]),
              unit_price: pick(item, ["Price", "UnitPrice"]),
              amount: pick(item, ["Total", "Amount"]),
              tax_rate: pick(item, ["TaxRate", "Rate"]),
            };
          })
        : [],
      confidence: 90,
      costMicros: 60_000,
      raw: body,
    };
  }
}
