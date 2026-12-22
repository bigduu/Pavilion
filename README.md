# Pavilion

[Visit the site](https://bigduu.github.io/Pavilion/?lang=en) · [Download Bodhi](https://bigduu.github.io/Pavilion/download?lang=en) · [First run](https://bigduu.github.io/Pavilion/docs?lang=en#first-run) · [简体中文](README.zh-CN.md)

Pavilion is the official website and documentation for [Bodhi AI](https://github.com/bigduu/Bodhi-AI). Find the desktop installer, walk through your first task, or learn how to connect your own app to the agent runtime.

![From the Bodhi homepage, open Download and follow Open quick start to the first-run guide.](docs/demos/site-tour-en.gif)

*Recorded in a local build of Pavilion. The download page links to the latest Bodhi release. The agent runs in the desktop app.*

[Interactive tour](https://bigduu.github.io/Pavilion/tour/?lang=en) · Dispatch two subagents, add the missing cover and decide whether to allow `npm test`. The interactive example runs locally in your browser.

For an offline preview, open [public/tour/index.html](public/tour/index.html) in a browser from your local checkout.

## Find the right guide

| I want to… | Start here |
| --- | --- |
| Compare what the desktop app and runtime do | [Features](https://bigduu.github.io/Pavilion/features?lang=en) |
| Install Bodhi from a terminal | [Installer and supported platforms](https://bigduu.github.io/Pavilion/download?lang=en#terminal-install) |
| Connect tools or schedule tasks | [Power-user guide](https://bigduu.github.io/Pavilion/docs?lang=en#power-users) |
| Call Bamboo from my application | [API overview](https://bigduu.github.io/Pavilion/docs?lang=en#api) · [API reference](https://github.com/bigduu/Bamboo-agent/blob/dev/docs/guides/API.md) |

## Run the site locally

Use Node.js 22.13+ on the 22.x line or Node.js 24 LTS, plus npm.

```sh
git clone https://github.com/bigduu/Pavilion.git
cd Pavilion
npm ci
npm run dev
```

Open the URL Vite prints with the `/Pavilion/` prefix. Use the language switch to check both versions of the page. A local preview needs no model key or running Bamboo instance.

## Contribute

- **Edit a page.** Find its route in [App.tsx](src/App.tsx). Update the [English](src/i18n/en.ts) and [Chinese](src/i18n/zh.ts) copy together.
- **Change a download.** Check [links and commands](src/constants.ts), the [installer](public/install.sh), and its [tests](scripts/test-install.sh). The desktop team publishes [release assets](https://github.com/bigduu/Bodhi-AI/releases).
- **Check the published layout.** Run `npm run lint`, `npm test`, and `npm run build`. Use `npm run preview` to check [Vite's project path](vite.config.ts) and reload a nested page. The [Pages workflow](.github/workflows/deploy-pages.yml) publishes the site.

[All repositories](https://github.com/bigduu/Zenith) · [MIT license](LICENSE)
