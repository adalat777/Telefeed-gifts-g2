import { defineConfig } from 'vite'

export default defineConfig({
  server: { host: true, port: 5173,
    // the jury film (film.html): Fragment gift animations (full card for the colour card, the symbols layer for the lens)
    proxy: { '/frag': { target: 'https://nft.fragment.com', changeOrigin: true, rewrite: (p) => p.replace(/^\/frag/, '') } } },
  build: { target: 'esnext' },
})
