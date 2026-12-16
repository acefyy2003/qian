import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "发票结构化 | 图片/PDF 一键转 Excel",
  description:
    "上传发票或收据的图片、PDF，自动识别号码、日期、金额、税号等字段，导出 Excel/CSV，并提供 /v1/extract API。",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="zh-CN">
      <body className="antialiased">{children}</body>
    </html>
  );
}
