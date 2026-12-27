// node render.mjs <dossier de données> [processus] : images JPEG -> data/fr/*.jpg
import { open } from './serve.mjs'; import { fork } from 'node:child_process'; import { fileURLToPath } from 'node:url'; import fs from 'node:fs';
const [, , data, jobs = '4', me] = process.argv, dir = data + '/fr';
if (me === undefined) { fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir); const t = Date.now(); let bad = 0, left = +jobs; for (let i = 0; i < +jobs; i++) fork(fileURLToPath(import.meta.url), [data, jobs, i]).on('exit', (c) => { bad ||= c; if (!--left) { console.log('images', fs.readdirSync(dir).length, ((Date.now() - t) / 1000 | 0) + ' s'); process.exit(bad); } }); }
else {
  const { p, close } = await open(data, { w: 1600, h: 900, vw: 1920, vh: 1080, film: true }); const L = await p.evaluate(() => film.shots.map((s) => s.cam.length)); let g = 0;
  // tranches de 12 images : charge répartie, peu de changements de plan
  for (let i = 0; i < L.length; i++) for (let f = 0; f < L[i]; f++, g++) { if (Math.floor(g / 12) % +jobs !== +me) continue; await p.evaluate(([a, b]) => frame(a, b), [i, f]); await p.screenshot({ path: `${dir}/${String(g).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 94 }); }
  await close();
}
