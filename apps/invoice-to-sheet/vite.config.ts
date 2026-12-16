import { defineConfig } from 'vite';

// 纯静态站点：构建产物直接丢到 Cloudflare Pages，无任何运行时服务端。
export default defineConfig({
  base: '/',
  build: {
    target: 'es2022',
    sourcemap: false,
  },
});
