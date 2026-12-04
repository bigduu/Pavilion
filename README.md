# Pavilion

[Official site](https://bigduu.github.io/Pavilion/) · [Download Bodhi](https://bigduu.github.io/Pavilion/download?lang=en) · [简体中文](README.zh-CN.md)

## Quick Start / Development

Use Node.js 22.13+ within the 22.x line, or Node.js 24+, and npm. This satisfies the locked jsdom dependency's engine range. These scripts are defined in `package.json`.

```bash
git clone https://github.com/bigduu/Pavilion.git
cd Pavilion
npm ci

npm run dev       # start the Vite dev server
npm run build     # typecheck (tsc -b) + production build
npm run preview   # preview the built site
npm run lint      # ESLint
npm run test      # Vitest (vitest run)
```

## Site source

- See [App.tsx](src/App.tsx) for page routes and layout.
- Public copy lives in [English](src/i18n/en.ts) and [Chinese](src/i18n/zh.ts).
- Download commands and repository links live in [constants.ts](src/constants.ts). See [Zenith's submodule list](https://github.com/bigduu/Zenith/blob/main/.gitmodules) for source ownership.
- The terminal installer and its tests live in [install.sh](public/install.sh) and [scripts/test-install.sh](scripts/test-install.sh).
- The [Pages workflow](.github/workflows/deploy-pages.yml) builds and deploys the site. The path prefix comes from the [Vite config](vite.config.ts).

[MIT license](LICENSE)
