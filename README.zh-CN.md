# Pavilion · Zenith 官方网站

[官网](https://bigduu.github.io/Pavilion/) · [菩提下载](https://bigduu.github.io/Pavilion/download?lang=zh) · [English](README.md)

## 快速开始 / 开发

需要 Node.js 22.13 及以上的 22.x 版本，或 Node.js 24 及以上版本，以及 npm；该范围满足已锁定 jsdom 依赖的引擎要求。以下脚本在 `package.json` 中定义。

```bash
git clone https://github.com/bigduu/Pavilion.git
cd Pavilion
npm ci

npm run dev       # 启动 Vite 开发服务器
npm run build     # 类型检查 (tsc -b) + 生产构建
npm run preview   # 本地预览构建产物
npm run lint      # ESLint
npm run test      # Vitest (vitest run)
```

## 网站源码

- 页面路由和布局见 [App.tsx](src/App.tsx)。
- 公开文案见[中文](src/i18n/zh.ts)和[英文](src/i18n/en.ts)。
- 下载指令和仓库链接见 [constants.ts](src/constants.ts)。各模块的路径和来源见 [Zenith 的子模块清单](https://github.com/bigduu/Zenith/blob/main/.gitmodules)。
- 安装脚本见 [install.sh](public/install.sh)，验证见[安装测试](scripts/test-install.sh)。
- Pages 的构建和部署见 [Actions 工作流](.github/workflows/deploy-pages.yml)。页面前缀由 [Vite 配置](vite.config.ts)指定。

项目采用 [MIT 许可证](LICENSE)。
