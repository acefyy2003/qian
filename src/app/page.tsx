import ExtractTool from "@/components/ExtractTool";
import { CREDIT_PACKS, PLANS } from "@/lib/billing/plans";

export default function Home() {
  const packs = Object.values(CREDIT_PACKS);

  return (
    <main className="mx-auto max-w-3xl px-5 py-12">
      <header className="flex items-center justify-between">
        <span className="text-lg font-semibold tracking-tight">票据结构化 · qian</span>
        <a
          href="#api"
          className="text-sm text-neutral-600 underline-offset-4 hover:text-neutral-900 hover:underline"
        >
          API 文档
        </a>
      </header>

      <section className="mt-10">
        <h1 className="text-3xl font-semibold leading-snug tracking-tight text-neutral-900">
          发票 / 收据一键结构化，导出 Excel
        </h1>
        <p className="mt-3 text-neutral-600">
          上传图片或 PDF，自动提取发票号码、开票日期、金额、税额、买卖方与税号，直接导出 CSV（Excel 可打开）。
          另有 <code className="rounded bg-neutral-200 px-1 py-0.5 text-sm">POST /v1/extract</code> 接口，适合批量对接财务系统。
        </p>
      </section>

      <section className="mt-8">
        <ExtractTool />
      </section>

      <section className="mt-12 grid gap-4 sm:grid-cols-3">
        {[PLANS.free, PLANS.pro].map((plan) => (
          <div key={plan.key} className="rounded-2xl border border-neutral-200 bg-white p-5">
            <p className="text-sm font-medium text-neutral-500">{plan.name}</p>
            <p className="mt-2 text-2xl font-semibold">
              {plan.priceCny === 0 ? "免费" : `¥${plan.priceCny}`}
              {plan.priceCny > 0 && <span className="text-sm font-normal text-neutral-500"> / 月</span>}
            </p>
            <ul className="mt-3 space-y-1 text-sm text-neutral-600">
              <li>每月 {plan.monthlyCredits} 页</li>
              <li>每分钟 {plan.ratePerMinute} 次请求</li>
              <li>单文件 ≤ {plan.maxFileMb}MB</li>
              <li>结果保留 {plan.historyDays} 天</li>
            </ul>
          </div>
        ))}

        <div className="rounded-2xl border border-neutral-900 bg-neutral-900 p-5 text-white">
          <p className="text-sm font-medium text-neutral-300">API 点数包</p>
          <ul className="mt-3 space-y-2 text-sm">
            {packs.map((p) => (
              <li key={p.key} className="flex items-baseline justify-between">
                <span className="text-neutral-300">{p.label}</span>
                <span className="text-lg font-semibold">¥{p.priceCny}</span>
              </li>
            ))}
          </ul>
          <p className="mt-3 text-xs text-neutral-400">点数不过期，按页计费，失败不扣点。</p>
        </div>
      </section>

      <section id="api" className="mt-12 rounded-2xl border border-neutral-200 bg-white p-6">
        <h2 className="text-lg font-semibold">API 调用示例</h2>
        <pre className="mt-3 overflow-x-auto rounded-lg bg-neutral-900 p-4 text-xs leading-relaxed text-neutral-100">
{`curl -X POST https://<your-domain>/v1/extract \\
  -H "Authorization: Bearer $QIAN_API_KEY" \\
  -F "file=@invoice.jpg"

# 或传远端文件
curl -X POST https://<your-domain>/v1/extract \\
  -H "Authorization: Bearer $QIAN_API_KEY" \\
  -H "Content-Type: application/json" \\
  -d '{"file_url":"https://example.com/invoice.png"}'`}
        </pre>
        <p className="mt-3 text-sm text-neutral-600">
          返回 <code className="rounded bg-neutral-100 px-1">fields</code>、<code className="rounded bg-neutral-100 px-1">items</code>、
          <code className="rounded bg-neutral-100 px-1">warnings</code> 与剩余点数；错误码见仓库 docs/api.md。
        </p>
      </section>

      <footer className="mt-12 border-t border-neutral-200 pt-6 text-xs text-neutral-500">
        <p>数据留存：原件默认处理完立即删除，仅保留结构化结果；不用于模型训练。</p>
        <p className="mt-1">本工具仅做票据信息提取，不提供任何规避监管或虚假报销用途。</p>
      </footer>
    </main>
  );
}
