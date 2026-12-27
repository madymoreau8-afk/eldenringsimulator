import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url'; import { createRequire } from 'node:module';
const here = path.dirname(fileURLToPath(import.meta.url)); const { chromium } = createRequire(import.meta.url)('playwright');
const MIME = { '.js': 'text/javascript', '.html': 'text/html', '.json': 'application/json', '.woff2': 'font/woff2' };
export async function open(data, { w = 1280, h = 720, vw = w, vh = h, film = false } = {}) {
  const srv = http.createServer((q, s) => { const u = decodeURIComponent(q.url.split('?')[0]); const f = u.startsWith('/m/') ? path.join(here, '../assets/node_modules', u.slice(3)) : u.startsWith('/assets/') ? path.join(here, '..', u) : /^\/(world|film)\.json$/.test(u) ? path.join(data, 'film_' + u.slice(1)) : path.join(here, u); fs.readFile(f, (e, b) => { if (e) { s.writeHead(404); return s.end(); } s.writeHead(200, { 'content-type': MIME[path.extname(f)] || 'application/octet-stream' }); s.end(b); }); }).listen(0);
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: vw, height: vh } }); p.on('console', (m) => ['error', 'warning'].includes(m.type()) && !/GPU stall/.test(m.text()) && console.log(m.text().slice(0, 600))); p.on('pageerror', (e) => console.log('ERR', e.message));
  await p.goto(`http://localhost:${srv.address().port}/stage.html?w=${w}&h=${h}${film ? '&film=/film.json' : ''}`); await p.waitForFunction('window.ready', null, { timeout: 90000 });
  return { p, close: async () => { await b.close(); srv.close(); } };
}
