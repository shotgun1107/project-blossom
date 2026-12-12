import { createReadStream, statSync } from 'node:fs'
import { resolve } from 'node:path'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import gameFiles from './game-files.json' with { type: 'json' }

// Vue의 HTML 대체 응답보다 먼저 처리한다. 없는 팩에 index.html을 보내면 로딩이 멈춘다.
function serveGame(server, root) {
  server.middlewares.use('/game', (req, res) => {
    const file = req.url.split('?')[0].slice(1)
    const path = resolve(root, 'game', file)
    const stat = Object.hasOwn(gameFiles, file) && statSync(path, { throwIfNoEntry: false })
    if (!stat || !stat.isFile()) return res.writeHead(404).end()
    if (!['GET', 'HEAD'].includes(req.method)) return res.writeHead(405).end()
    res.writeHead(200, {
      'Content-Type': gameFiles[file],
      'Content-Length': stat.size,
      'X-Frame-Options': 'SAMEORIGIN',
      'Cache-Control': 'no-cache',
    })
    if (req.method === 'HEAD') return res.end()
    createReadStream(path).on('error', () => res.destroy()).pipe(res)
  })
}

export default defineConfig({
  plugins: [
    vue(),
    {
      name: 'blossom-game',
      configureServer(server) {
        serveGame(server, server.config.publicDir)
      },
      configurePreviewServer(server) {
        serveGame(server, resolve(server.config.root, server.config.build.outDir))
      },
    },
  ],
  server: { proxy: { '/api/v1': 'http://127.0.0.1:8000' } },
})
