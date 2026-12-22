# Pavilion

[访问官网](https://bigduu.github.io/Pavilion/?lang=zh) · [下载菩提](https://bigduu.github.io/Pavilion/download?lang=zh) · [第一次运行](https://bigduu.github.io/Pavilion/docs?lang=zh#first-run) · [English](README.md)

Pavilion 是[菩提 Bodhi AI](https://github.com/bigduu/Bodhi-AI) 的官网和文档站。在这里可以找到桌面安装包，跟着指南完成第一个任务，也可以了解如何把智能体接入自己的应用。

![在菩提官网打开下载页，点击「查看快速开始」，进入「第一次运行」指南。](docs/demos/site-tour-zh.gif)

*录自本地构建的 Pavilion 网站。下载页指向菩提的最新发布版，智能体在桌面应用中运行。*

[动手试试](https://bigduu.github.io/Pavilion/tour/?lang=zh) · 分派两个子代理，补上缺失的封面，再决定是否允许执行 `npm test`。交互示例在浏览器本地运行。

如需离线预览，用浏览器打开本地仓库中的 [public/tour/index.html](public/tour/index.html)。

## 找到需要的指南

| 我想做什么 | 从哪里开始 |
| --- | --- |
| 了解桌面应用和运行时分别能做什么 | [功能介绍](https://bigduu.github.io/Pavilion/features?lang=zh) |
| 在终端安装菩提 | [安装脚本与支持的平台](https://bigduu.github.io/Pavilion/download?lang=zh#terminal-install) |
| 连接工具或设置定时任务 | [进阶玩法](https://bigduu.github.io/Pavilion/docs?lang=zh#power-users) |
| 在自己的应用中调用 Bamboo | [API 概览](https://bigduu.github.io/Pavilion/docs?lang=zh#api) · [API 参考](https://github.com/bigduu/Bamboo-agent/blob/dev/docs/guides/API.md) |

## 在本地运行网站

使用 Node.js 22.x（至少 22.13）或 Node.js 24 LTS，并安装 npm。

```sh
git clone https://github.com/bigduu/Pavilion.git
cd Pavilion
npm ci
npm run dev
```

打开 Vite 输出的带有 `/Pavilion/` 前缀的网址，用语言切换按钮检查中英文页面。预览网站无需配置模型密钥或启动 Bamboo。

## 参与维护

- **修改页面。** 在 [App.tsx](src/App.tsx) 中查找路由，同时更新[英文](src/i18n/en.ts)和[中文](src/i18n/zh.ts)文案。
- **调整下载入口。** 核对[链接和命令](src/constants.ts)、[安装脚本](public/install.sh)及其[测试](scripts/test-install.sh)。桌面安装包由[菩提仓库](https://github.com/bigduu/Bodhi-AI/releases)发布。
- **检查发布效果。** 依次运行 `npm run lint`、`npm test` 和 `npm run build`。运行 `npm run preview`，核对 [Vite 的路径前缀](vite.config.ts)，并刷新子页面确认能直接打开。网站由 [Pages 工作流](.github/workflows/deploy-pages.yml)发布。

[全部仓库](https://github.com/bigduu/Zenith) · [MIT 许可证](LICENSE)
