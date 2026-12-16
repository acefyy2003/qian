"use client";

import { useRef, useState } from "react";

interface InvoiceItem {
  name: string | null;
  spec: string | null;
  unit: string | null;
  quantity: string | null;
  unit_price: string | null;
  amount: string | null;
  tax_rate: string | null;
}

interface Invoice {
  doc_type: string;
  invoice_type: string | null;
  invoice_code: string | null;
  invoice_number: string | null;
  issue_date: string | null;
  seller: { name: string | null; tax_id: string | null };
  buyer: { name: string | null; tax_id: string | null };
  currency: string;
  amount_excl_tax: string | null;
  tax_amount: string | null;
  total_amount: string | null;
  items: InvoiceItem[];
  warnings: string[];
  confidence: number;
}

interface ApiResponse {
  id: string;
  invoice: Invoice;
  csv: string;
  meta: { provider: string; latency_ms: number; demo_used: number; demo_limit: number };
}

const FIELD_LABELS: Array<[string, (inv: Invoice) => string]> = [
  ["发票类型", (i) => i.invoice_type ?? "—"],
  ["发票代码", (i) => i.invoice_code ?? "—"],
  ["发票号码", (i) => i.invoice_number ?? "—"],
  ["开票日期", (i) => i.issue_date ?? "—"],
  ["销售方", (i) => i.seller.name ?? "—"],
  ["销售方税号", (i) => i.seller.tax_id ?? "—"],
  ["购买方", (i) => i.buyer.name ?? "—"],
  ["购买方税号", (i) => i.buyer.tax_id ?? "—"],
  ["不含税金额", (i) => (i.amount_excl_tax ? `¥${i.amount_excl_tax}` : "—")],
  ["税额", (i) => (i.tax_amount ? `¥${i.tax_amount}` : "—")],
  ["价税合计", (i) => (i.total_amount ? `¥${i.total_amount}` : "—")],
];

export default function ExtractTool() {
  const inputRef = useRef<HTMLInputElement>(null);
  const [file, setFile] = useState<File | null>(null);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<ApiResponse | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function submit() {
    if (!file || loading) return;
    setLoading(true);
    setError(null);
    setResult(null);

    try {
      const form = new FormData();
      form.append("file", file);
      const res = await fetch("/api/playground/extract", { method: "POST", body: form });
      const body = await res.json();
      if (!res.ok) {
        setError(body?.error?.message ?? "识别失败，请重试");
      } else {
        setResult(body as ApiResponse);
      }
    } catch {
      setError("网络错误，请重试");
    } finally {
      setLoading(false);
    }
  }

  function downloadCsv() {
    if (!result) return;
    const blob = new Blob([result.csv], { type: "text/csv;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `${result.invoice.invoice_number ?? result.id}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  return (
    <div className="rounded-2xl border border-neutral-200 bg-white p-6 shadow-sm">
      <div
        onClick={() => inputRef.current?.click()}
        onDragOver={(e) => e.preventDefault()}
        onDrop={(e) => {
          e.preventDefault();
          const f = e.dataTransfer.files?.[0];
          if (f) setFile(f);
        }}
        className="flex cursor-pointer flex-col items-center justify-center gap-2 rounded-xl border-2 border-dashed border-neutral-300 bg-neutral-50 px-6 py-10 text-center transition hover:border-neutral-400 hover:bg-neutral-100"
      >
        <span className="text-base font-medium text-neutral-800">
          {file ? file.name : "拖入发票图片 / PDF，或点击选择文件"}
        </span>
        <span className="text-xs text-neutral-500">支持 JPG / PNG / WebP / PDF，单文件 ≤ 5MB，默认不保存原件</span>
        <input
          ref={inputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp,application/pdf"
          className="hidden"
          onChange={(e) => setFile(e.target.files?.[0] ?? null)}
        />
      </div>

      <div className="mt-4 flex items-center gap-3">
        <button
          onClick={submit}
          disabled={!file || loading}
          className="rounded-lg bg-neutral-900 px-4 py-2 text-sm font-medium text-white transition disabled:cursor-not-allowed disabled:bg-neutral-300"
        >
          {loading ? "识别中…" : "开始识别"}
        </button>
        {result && (
          <button
            onClick={downloadCsv}
            className="rounded-lg border border-neutral-300 px-4 py-2 text-sm font-medium text-neutral-800 hover:bg-neutral-50"
          >
            下载 CSV（Excel 可直接打开）
          </button>
        )}
        {result && (
          <span className="text-xs text-neutral-500">
            耗时 {result.meta.latency_ms}ms · 引擎 {result.meta.provider} · 今日剩余 {Math.max(0, result.meta.demo_limit - result.meta.demo_used)} 次
          </span>
        )}
      </div>

      {error && (
        <p className="mt-4 rounded-lg bg-red-50 px-4 py-3 text-sm text-red-700">{error}</p>
      )}

      {result && (
        <div className="mt-6">
          <div className="flex flex-wrap items-center gap-3">
            <span className="rounded-full bg-emerald-50 px-3 py-1 text-xs font-medium text-emerald-700">
              识别成功 · 置信度 {result.invoice.confidence}
            </span>
            {result.invoice.warnings.length > 0 && (
              <span className="rounded-full bg-amber-50 px-3 py-1 text-xs text-amber-700">
                提示：{result.invoice.warnings.join("、")}
              </span>
            )}
          </div>

          <table className="mt-4 w-full text-sm">
            <tbody>
              {FIELD_LABELS.map(([label, get]) => (
                <tr key={label} className="border-b border-neutral-100 last:border-0">
                  <td className="w-36 py-2 pr-4 text-neutral-500">{label}</td>
                  <td className="py-2 font-medium text-neutral-900">{get(result.invoice)}</td>
                </tr>
              ))}
            </tbody>
          </table>

          {result.invoice.items.length > 0 && (
            <div className="mt-5 overflow-x-auto">
              <p className="mb-2 text-xs font-medium text-neutral-500">商品明细</p>
              <table className="w-full text-xs">
                <thead className="bg-neutral-50 text-neutral-500">
                  <tr>
                    <th className="px-2 py-2 text-left">名称</th>
                    <th className="px-2 py-2 text-left">规格</th>
                    <th className="px-2 py-2 text-right">数量</th>
                    <th className="px-2 py-2 text-right">单价</th>
                    <th className="px-2 py-2 text-right">金额</th>
                    <th className="px-2 py-2 text-right">税率</th>
                  </tr>
                </thead>
                <tbody>
                  {result.invoice.items.map((item, idx) => (
                    <tr key={idx} className="border-b border-neutral-100">
                      <td className="px-2 py-2">{item.name ?? "—"}</td>
                      <td className="px-2 py-2">{item.spec ?? "—"}</td>
                      <td className="px-2 py-2 text-right">{item.quantity ?? "—"}</td>
                      <td className="px-2 py-2 text-right">{item.unit_price ?? "—"}</td>
                      <td className="px-2 py-2 text-right">{item.amount ?? "—"}</td>
                      <td className="px-2 py-2 text-right">{item.tax_rate ?? "—"}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
