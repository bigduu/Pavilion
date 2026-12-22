/// <reference types="vitest/config" />
import { copyFileSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { defineConfig, type Plugin } from 'vite'
import react from '@vitejs/plugin-react'

// Project site: https://bigduu.github.io/Pavilion/
const pagesBase = '/Pavilion/'

/** GitHub Pages has no SPA rewrite. Deep links need a copy of index.html at 404.html. */
function pagesFiles(): Plugin {
  return {
    name: 'pavilion-pages-files',
    apply: 'build',
    closeBundle() {
      const dist = resolve('dist')
      // The original URL remains valid for commands copied from older READMEs.
      mkdirSync(resolve(dist, 'latest'), { recursive: true })
      copyFileSync(resolve(dist, 'install.sh'), resolve(dist, 'latest/install.sh'))
      copyFileSync(resolve(dist, 'index.html'), resolve(dist, '404.html'))
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  base: pagesBase,
  plugins: [react(), pagesFiles()],
  test: {
    globals: true,
    environment: 'jsdom',
    setupFiles: './src/test/setup.ts',
  },
})
