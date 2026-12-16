# qian

以「尽可能自动化、零启动资金」为前提的赚钱项目仓库。前期只用免费额度与免费托管；收入最多 50% 再投入，其余 50% 归 Owner。
合规底线：不刷量、不垃圾营销、不爬隐私数据、不欺诈、不绕过平台规则。

## 项目线

| 线 | 项目 | 状态 | 说明 |
| --- | --- | --- | --- |
| 2 | [发票转表](./apps/invoice-to-sheet/) | 骨架已跑通 | 浏览器端把电子发票/收据 PDF 转 Excel：纯静态、文件不上传、离线 License 解锁 Pro |

> 线 1 / 线 3 待补充；当前仓库只落地了线 2，避免空目录占位。

## 目录约定

```
qian/
├─ apps/                     # 每条产品线一个独立、可单独构建部署的应用
│  └─ invoice-to-sheet/      # 线 2（Vite + TypeScript，Cloudflare Pages 托管）
└─ .github/workflows/        # 各应用的构建 / 测试 / 部署流水线
```

- 每个 app 自带 `package.json`、锁文件与 README，互不干扰；
- 不建根级 workspaces，避免 Cloudflare Pages 的 Root directory 与 Actions 缓存配置变复杂；
- 新增产品线时复制同样的“应用自治”结构即可。

## 技术选型原则

1. 优先**纯静态**：没有常驻服务端、没有数据库，成本为 0；
2. 优先**浏览器本地计算**：数据不出用户设备，天然规避隐私合规成本；
3. 收费尽量**离线**：不做支付 API 回调，用离线签名的 License 码，人工发放；
4. 单人可维护：依赖少、构建快、有自动化测试与一键部署。

## 快速开始

```bash
cd apps/invoice-to-sheet
npm ci
npm run dev
```

完整架构、部署、License 签发与已知限制见 [apps/invoice-to-sheet/README.md](./apps/invoice-to-sheet/README.md)。
