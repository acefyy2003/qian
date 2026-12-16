# 发票转表 · invoice-to-sheet

qian 团队的「线 2」：在浏览器里把**电子发票 / 收据 PDF** 转成 Excel / CSV。
纯静态前端，**文件不上传、不落盘、无跟踪**，零服务器、零数据库、零启动成本。

- 线上形态：Cloudflare Pages 静态站点（免费额度足够）
- 收费形态：爱发电收款 + Owner 手工发放**离线 Ed25519 License**，无支付 API、无后端
- 免费版：单文件解析 + CSV 导出
- Pro：批量解析（最多 20 个）+ Excel 导出（汇总表 + 明细表）

---

## 1. 为什么是这套架构（零预算约束下的取舍）

| 方案 | 结论 | 原因 |
| --- | --- | --- |
| 云 OCR + 后端 + Postgres + 对象存储 | 否 | 有固定月成本、要处理文件留存与隐私合规，冷启动阶段收益覆盖不了成本 |
| 浏览器本地 pdf.js + 规则解析 + SheetJS | **采用** | 0 元托管、无数据出境、无后端运维，单人可维护 |
| 服务端 License 校验 | 否 | 需要数据库/接口；改为离线签名，前端内置公钥校验 |
| 在线支付回调自动发码 | 否 | 需要后端与支付资质；改为爱发电人工发放，量小可承受 |

代价与取舍：

- **规则解析**比 OCR 便宜、快、准，但只对「有文本层」的电子发票有效；扫描件识别不了（见第 8 节）。
- **离线 License 无法吊销**，依赖买家本机时间；用较短授权周期 + 人工风控来兜底。
- 无后端意味着**没有使用统计**，产品迭代只能靠买家主动反馈；这是隐私承诺的一部分。

## 2. 架构

```
用户浏览器（唯一的数据边界）
┌────────────────────────────────────────────────────────────────────┐
│ index.html + src/main.ts（原生 TS，无框架）                          │
│                                                                    │
│  File / 拖拽 / 示例样张                                             │
│        │  ArrayBuffer（仅内存）                                     │
│        ▼                                                           │
│  src/pdf/extract.ts    pdf.js（Web Worker，同源 .mjs）              │
│        │               每页 textContent → 按 y 聚行、按 x 切列       │
│        ▼                                                           │
│  src/parse/*           规则/正则：发票号码、日期、购销方、税号、      │
│        │               金额/税额/价税合计、明细行；收据走另一套规则    │
│        ▼                                                           │
│  预览卡片（字段 + 明细 + 置信度 + 提示）                             │
│        │                                                           │
│        ├─→ src/export/csv.ts     免费                              │
│        └─→ src/export/xlsx.ts    Pro（动态 import，按需加载）        │
│                                                                    │
│  src/license/verify.ts  @noble/ed25519 本地验签（公钥由 VITE_ 注入） │
└────────────────────────────────────────────────────────────────────┘
        │ 只有静态资源请求（HTML/JS/CSS/worker/cmaps）
        ▼
Cloudflare Pages（免费计划，无 Functions） ← GitHub Actions 构建并部署
```

关键设计：

1. **数据边界 = 浏览器**。PDF 只经过 `File.arrayBuffer()`，解析完即随函数作用域释放；不写 IndexedDB / OPFS / localStorage（localStorage 只存 License 码）。
2. **pdf.js 懒加载**。首屏 32 KB JS（gzip 14 KB），首次解析才加载 pdf.js（gzip 98 KB）+ worker（1.3 MB）。cmaps / 标准字体随构建复制到 `public/pdfjs/`，避免运行期请求第三方 CDN。
3. **按行 + 按列还原版面**。pdf.js 的文本项是零散字符，本项目先按 `y` 聚行（容差 2.5pt），再按水平间隙切单元格，最后用「表头定位 + 从右往左取数」解析明细，比整段正则稳。
4. **NFKC + 部首映射**。PDF 文本层常把「方/日/子/金」编码成康熙部首（⽅⽇⼦⾦），NFKC 处理大部分，CJK 部首补充区（如 ⻘→青、⻓→长）用显式映射表补齐。
5. **Pro 纯前端门禁**。只影响「导出按钮/批量上限」，不隐藏解析能力；破解成本低，但目标客户是会计/行政而非黑客，靠 License 码 + 定价合理性即可。

## 3. 目录结构

```
apps/invoice-to-sheet/
├─ index.html                  # 单页骨架（无框架）
├─ src/
│  ├─ main.ts                  # UI 状态机：上传 → 解析 → 预览 → 导出 / 激活
│  ├─ styles.css
│  ├─ config.ts                # VITE_LICENSE_PUBKEY / VITE_PRO_URL
│  ├─ legal.ts                 # 隐私声明、免责声明（单一文案来源）
│  ├─ types.ts                 # ParsedDocument 等数据模型
│  ├─ pdf/
│  │  ├─ extract.ts            # pdf.js 取文本层（懒加载）
│  │  └─ text-layout.ts        # 聚行 / 拼文本（纯函数，可单测）
│  ├─ parse/
│  │  ├─ index.ts              # 类型判定分发
│  │  ├─ invoice.ts            # 发票 / 数电票规则
│  │  ├─ receipt.ts            # 收据规则
│  │  ├─ layout.ts             # 行 → 单元格
│  │  └─ normalize.ts          # NFKC、部首映射、金额/日期解析
│  ├─ export/
│  │  ├─ rows.ts               # 统一列定义
│  │  ├─ csv.ts                # 带 BOM 的 UTF-8 CSV
│  │  └─ xlsx.ts               # SheetJS 汇总 + 明细（Pro，动态加载）
│  └─ license/
│     ├─ verify.ts             # Ed25519 验签、有效期、载荷校验
│     └─ store.ts              # localStorage 读写
├─ tools/
│  ├─ license-keygen.mjs       # init / issue / verify（私钥只落本机 .keys/）
│  ├─ make-sample-invoice.mjs  # 用本机 Chrome 生成合成样张 PDF
│  ├─ copy-pdfjs-assets.mjs    # 复制 cmaps / standard_fonts → public/pdfjs
│  └─ dump-text.mjs            # 调试：打印 PDF 文本层
├─ tests/                      # vitest：license / 真实 PDF e2e / 导出
├─ public/
│  ├─ samples/sample-invoice.pdf  # 合成样张（无真实企业信息）
│  ├─ _headers                 # CSP、安全响应头、缓存策略
│  ├─ favicon.svg
│  └─ robots.txt
├─ .env.example
├─ package.json
├─ tsconfig.json
├─ vite.config.ts
├─ vitest.config.ts
└─ .gitignore                  # 忽略 .keys/、.env.local、dist/、public/pdfjs/
```

## 4. 本地运行

要求：Node.js ≥ 20.19（推荐 22）。

```bash
cd apps/invoice-to-sheet
npm ci
npm run dev        # http://localhost:5173
```

不需要任何环境变量也能跑：不配 `VITE_LICENSE_PUBKEY` 时，Pro 入口会提示“未配置公钥”，免费功能（解析 + CSV）完全可用。

带 Pro 本地联调：

```bash
cp .env.example .env.local
node tools/license-keygen.mjs init          # 生成 .keys/（gitignore）
node tools/license-keygen.mjs issue --lic DEMO-0001 --days 365
# 把 init 输出的公钥写进 .env.local 的 VITE_LICENSE_PUBKEY，然后
npm run dev
```

> 如果 `.keys/` 里已经有一套密钥（例如本仓库交付时的**本地演示密钥**），`init` 会拒绝覆盖。
> 正式开卖前请执行 `node tools/license-keygen.mjs init --force` 重新生成，并把新公钥同步到部署环境；
> 演示密钥签发的码只能用于本地预览，不要对外发放。

其他命令：

```bash
npm test            # vitest：License 验签 / 真实 PDF 解析 / CSV·Excel 导出
npm run typecheck   # tsc --noEmit
npm run build       # 复制 pdfjs 资源 + 类型检查 + 打包到 dist/
npm run preview     # 本地预览 dist（默认 4173）
npm run make:sample # 重新生成 public/samples/sample-invoice.pdf（需本机 Chrome）
```

## 5. 部署到 Cloudflare Pages（免费）

### 方式 A：Pages 的 Git 集成（推荐，最省心）

1. Cloudflare Dashboard → Workers & Pages → Create → Pages → Connect to Git，选 `acefyy2003/qian`。
2. 配置：
   - Framework preset：`Vite`
   - Root directory：`apps/invoice-to-sheet`
   - Build command：`npm ci && npm run build`
   - Build output directory：`dist`
   - Node version 变量：`NODE_VERSION=22`
3. Environment variables（Production 与 Preview 都加）：`VITE_LICENSE_PUBKEY`，可选 `VITE_PRO_URL`。
4. 保存后首次部署，得到 `https://<project>.pages.dev`（免费子域，无需买域名）。

### 方式 B：GitHub Actions + wrangler

工作流在 [`.github/workflows/deploy-invoice-to-sheet.yml`](../../.github/workflows/deploy-invoice-to-sheet.yml)，构建与测试总会跑，部署仅在仓库变量 `ENABLE_CF_PAGES=true` 时执行。

一次性准备：

```bash
# 1) 建 Pages 项目（免费），production 分支 main
npx wrangler@4 pages project create qian-invoice --production-branch=main

# 2) GitHub 仓库变量（Settings → Variables）
#    VITE_LICENSE_PUBKEY = <公钥>
#    VITE_PRO_URL        = <爱发电商品页>
#    ENABLE_CF_PAGES     = true
#    CF_PAGES_PROJECT    = qian-invoice（可选）
# 3) GitHub 仓库 Secrets（Settings → Secrets）
#    CLOUDFLARE_API_TOKEN（Pages:Edit 权限）
#    CLOUDFLARE_ACCOUNT_ID
```

之后 push 到 `main`（且改动命中 `apps/invoice-to-sheet/**`）即自动构建、测试、部署。

### 安全响应头

`public/_headers` 会随构建进入 `dist/`，Cloudflare Pages 自动生效：

- `default-src 'self'`、`connect-src 'self'`：即使被注入脚本也无法把文件外发；
- `frame-ancestors 'none'`、`X-Content-Type-Options: nosniff`、`Referrer-Policy: no-referrer`；
- 关掉 `geolocation / camera / microphone / payment` 权限。

> 注意：`_headers` 只在 Cloudflare Pages 生效；`vite dev` 下不生效，本地开发不受影响。

## 6. Pro：离线 License 方案

### 6.1 码格式

```
QIAN1.<base64url(payload JSON)>.<base64url(Ed25519 签名)>
```

`payload`：

```json
{ "v": 1, "sku": "invoice-pro", "lic": "AFD-2026-0001", "iat": "2026-12-16", "exp": "2027-12-16", "note": "可选" }
```

- 签名对象是 **payload 的 base64url 字符串本身**，不做 JSON 规范化，避免字段顺序导致验签失败；
- `exp` 为 `null` 或缺省 = 永久；到期日当天 23:59:59（UTC+8）前仍有效；
- `lic` 写爱发电订单号，便于人工对账；
- 前端用 `@noble/ed25519` 的 `verifyAsync`（WebCrypto SHA-512）在本地验签，**不发任何请求**。

### 6.2 密钥与签发流程（Owner 操作）

```bash
cd apps/invoice-to-sheet
node tools/license-keygen.mjs init                # 只执行一次，生成 .keys/qian-license-private.pem
node tools/license-keygen.mjs issue --lic AFD-2026-0001 --days 365
node tools/license-keygen.mjs verify "QIAN1...."  # 自检
```

- `init` 打印 `VITE_LICENSE_PUBKEY=<hex>`：填到 Cloudflare Pages 环境变量 / GitHub 变量后重新部署；
- **私钥只在 Owner 本机 `.keys/`，已被 `.gitignore` 忽略；不要放进仓库、不要放进 CI Secrets、不要发给买家**；
- 建议私钥离线备份（加密盘/U 盘），丢失后仍可验证旧码，但无法再签发；
- 私钥泄露的处理：`init --force` 换新钥 → 更新公钥 → 重新部署 → 给已购用户补发新码（旧码失效）。

发放话术模板（爱发电私信/自动发货）：

> 感谢支持！你的 Pro License（请整段复制，仅一行）：
> `QIAN1.xxxxx.yyyyy`
> 使用方法：打开站点 → 右上角「激活 Pro」→ 粘贴 → 校验并激活。校验在你本机完成，不会上传任何信息。有效期至 2027-12-16。

### 6.3 为什么不做支付 API

- 爱发电收款支持人民币、需实名，符合团队约束；
- 接支付回调必须暴露后端与密钥，违背零成本/零运维；
- 当前量级人工发码完全可承受，且能顺便做人工风控（退款、异常订单）。

### 6.4 已知风险

- 离线 License 无法远程吊销、可被改本机时间绕过；
- 前端代码里能拿到公钥与验签逻辑，理论上可被 patch；
- 缓解：授权周期不宜过长（如 365 天）、价格锚定在“省一次手工录入的时间”、不把破解当作主要威胁模型。

## 7. 隐私与免责

- 文案单一来源：`src/legal.ts`；
- 展示位置：
  1. 首屏操作区下方的常驻提示（`文件不会离开你的设备`）；
  2. 页面底部「隐私声明与免责声明」折叠区；
  3. Pro 激活弹窗底部；
  4. 本 README 第 7 节；
  5. 爱发电商品页 + License 发放说明（复制第 7 节文字）。

要点：

- 文件只读入内存，不上传、不落盘、不写 IndexedDB、无统计/广告脚本；
- 唯一本地存储是 License 码（localStorage），可一键清除；
- 托管方 Cloudflare 可能记录常规访问日志（IP/UA），与文件内容无关；
- 解析结果仅供录入辅助，须与原始票据核对；不构成财税/法律意见；禁止用于伪造、篡改、重复报销。

## 8. 已知限制

1. **仅支持有文本层的 PDF**。扫描件 / 图片型 PDF（`textLength < 20`）会直接提示需要 OCR，不会瞎猜。
2. **版式适配有限**。规则针对常见增值税电子发票、数电票（电子发票（普通发票/专用发票））与简单收据；不同开票平台/地方的版式可能缺字段，结果里会给「置信度」和逐条提示。
3. **明细行启发式**。按表头列定位 + 从右向左取金额/税率/税额；列顺序特别、合并单元格、跨页明细可能识别不全。
4. **不做真伪校验**。没有税务接口，不验签、不查重、不判重号。
5. **多页发票**按行顺序聚合，若“合计”在后续页且被版式打断，可能抓不到（会给提示）。
6. **浏览器要求**：支持 ES2022 的现代浏览器（Chrome/Edge 111+、Safari 16.4+、Firefox 115+ 一类）；不支持 IE。
7. **localStorage 被禁用**（隐私模式）时，License 每次打开都要重新粘贴。
8. 单文件上限 20 MB、免费版单次 1 个文件、Pro 单次 20 个文件（前端限制，可在 `src/main.ts` 调整）。

## 9. 后续可选：免费额度 OCR 兜底（本次不接）

触发条件（已预留在 `src/parse/index.ts`）：`extracted.textLength < 20` 或整页无文本项。

推荐接入顺序：

1. **首选 Tesseract.js（纯浏览器，零成本、不破坏隐私承诺）**
   - 新增 `src/ocr/tesseract.ts`，实现 `recognizePdf(data): Promise<ExtractedText>`；
   - `chi_sim` 训练数据（约 10–20 MB）按需从同源 `public/ocr/` 加载，或首次使用时 fetch（会破坏“无外部请求”，需在隐私声明中明示）；
   - UI 加开关「扫描件 OCR（较慢）」，默认关闭；
   - 输出结构直接复用 `TextItem[]/TextLine[]`，解析层零改动。
   - 代价：中文小票准确率一般、移动端 CPU 慢；适合“有总比没有好”。
2. **若准确率不够，再考虑免费额度云 OCR**
   - 候选：Cloudflare Workers AI（有免费额度，需 Worker 代理 Key）、Google Cloud Vision（每月 1000 页免费，但需后端代理）。
   - 这一步会引入后端/密钥托管，且上传图片与“文件不上传”冲突，**必须改隐私声明并让用户显式勾选**；
   - 建议只在 Pro 版提供，并把免费额度写进成本监控（每月用量告警）。
3. 无论哪条路线，接口都收敛到 `recognizePdf → ExtractedText`，解析与导出层不需要改动。

**当前状态：未安装 OCR 依赖、未发任何外部请求。**

## 10. 成本

| 项目 | 费用 |
| --- | --- |
| Cloudflare Pages（静态托管、带宽不限、500 次构建/月） | 0 |
| GitHub Actions（public 仓库） | 0 |
| 数据库 / 对象存储 / 后端 / 支付 API | 无 |
| 域名（可选） | 用 `*.pages.dev` 免费子域即为 0 |
| 爱发电提现手续费 | 从收入中扣，非前置成本 |

## 11. 验证结果（本次交付实测）

```bash
$ npm test
✓ tests/license.test.ts  (9 tests)   # 验签 / 篡改 / 过期 / 换错公钥
✓ tests/pdf.test.ts      (2 tests)   # 真实 PDF：pdf.js 文本层 → 字段/明细
✓ tests/parse.test.ts    (3 tests)   # 收据、扫描件兜底、无法判断类型
✓ tests/export.test.ts   (2 tests)   # CSV BOM+表头；XLSX 汇总/明细可回读
Tests  16 passed

$ npm run build
dist/assets/index-*.js        31.80 kB │ gzip:  14.00 kB
dist/assets/xlsx-*.js        331.73 kB │ gzip: 108.69 kB   （Pro 导出时加载）
dist/assets/extract-*.js     333.82 kB │ gzip:  98.51 kB   （首次解析时加载）
dist/assets/pdf.worker.min-*.mjs 1,375.84 kB               （pdf.js worker）
```

浏览器实测（Chrome 157 + CDP 自动化，`npm run preview`）：

- 载入示例样张 → 1 张卡片，字段置信度 100%；
- 识别结果：号码 `24312000000012345678`、日期 `2026-03-15`、购买方「杭州云帆科技有限公司」、销售方「上海青禾设计工作室」、金额 ¥15,000.00、税额 ¥900.00、价税合计 ¥15,900.00、大写「壹万伍仟玖佰圆整」、明细 2 行（各含 6% / 720、180）；
- 激活 Pro（离线 License）→ 徽标变为「Pro · 至 2027-12-16」，`localStorage` 写入成功；
- 点击导出：实际落盘 `发票转表_20261216-1038.csv`（475 B）与 `.xlsx`（20,597 B），XLSX 回读校验通过，控制台 0 异常。

## 12. 验证样张说明

`public/samples/sample-invoice.pdf` 由 `tools/make-sample-invoice.mjs` 用本机 Chrome 打印 `tests/fixtures/sample-invoice.html` 生成，
企业名、税号、金额均为虚构，页面上标注「样本 SAMPLE」，不可用于任何报销/入账场景。
