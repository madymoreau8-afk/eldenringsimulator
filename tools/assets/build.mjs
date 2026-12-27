// three.js models -> (1) Luau mesh data for runtime EditableMesh, (2) GLB for Studio's importer, (3) JSON for the viewer.
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { T } from './kit.mjs'; import * as M from './models.mjs';
import { toCreasedNormals, mergeVertices } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js';
globalThis.FileReader ??= class { readAsArrayBuffer(b) { b.arrayBuffer().then((r) => { this.result = r; this.onloadend?.(); }); } readAsDataURL(b) { b.arrayBuffer().then((r) => { this.result = 'data:application/octet-stream;base64,' + Buffer.from(r).toString('base64'); this.onloadend?.(); }); } };
const here = path.dirname(fileURLToPath(import.meta.url)), root = path.resolve(here, '../..');
const luaDir = root + '/src/shared/Meshes', glb = root + '/assets/glb';
for (const d of [luaDir, glb]) { fs.rmSync(d, { recursive: true, force: true }); fs.mkdirSync(d, { recursive: true }); }
const ABC = Array.from({ length: 92 }, (_, i) => String.fromCharCode(35 + i)).filter((c) => c !== '\\').slice(0, 90);
const enc2 = (n) => ABC[Math.floor(n / 90)] + ABC[n % 90];
// hemisphere ambient occlusion, uniform grid accelerated
function bakeAO(tris, P, N) {
  const box = new T.Box3().setFromArray(tris), size = box.getSize(new T.Vector3()), R = Math.max(size.x, size.y, size.z) * 0.22, cell = Math.max(size.x, size.y, size.z) / 14 + 1e-6;
  const grid = new Map(), key = (x, y, z) => x + y * 64 + z * 4096, ci = (v, a) => Math.floor((v - box.min[a]) / cell) + 2;
  for (let t = 0; t < tris.length; t += 9) {
    const lo = [], hi = []; ['x', 'y', 'z'].forEach((a, k) => { const v = [tris[t + k], tris[t + 3 + k], tris[t + 6 + k]]; lo[k] = ci(Math.min(...v), a); hi[k] = ci(Math.max(...v), a); });
    for (let x = lo[0]; x <= hi[0]; x++) for (let y = lo[1]; y <= hi[1]; y++) for (let z = lo[2]; z <= hi[2]; z++) { const k = key(x, y, z); (grid.get(k) || grid.set(k, []).get(k)).push(t); }
  }
  const dirs = Array.from({ length: 22 }, (_, i) => { const y = 1 - (i + 0.5) / 22, r = Math.sqrt(1 - y * y), a = i * 2.39996; return [r * Math.cos(a), y, r * Math.sin(a)]; });
  const ray = new T.Ray(), hit = new T.Vector3(), a = new T.Vector3(), b = new T.Vector3(), c = new T.Vector3(), up = new T.Vector3(0, 1, 0), q = new T.Quaternion();
  return P.map((p, i) => {
    q.setFromUnitVectors(up, N[i]); ray.origin.copy(p).addScaledVector(N[i], R * 0.02 + 0.004); let occ = 0;
    for (const d of dirs) {
      ray.direction.set(...d).applyQuaternion(q); let near = R; const seen = new Set();
      for (let s = 0; s <= R; s += cell * 0.5) { const x = ci(ray.origin.x + ray.direction.x * s, 'x'), y = ci(ray.origin.y + ray.direction.y * s, 'y'), z = ci(ray.origin.z + ray.direction.z * s, 'z'), k = key(x, y, z); if (seen.has(k)) continue; seen.add(k);
        for (const t of grid.get(k) || []) { a.fromArray(tris, t); b.fromArray(tris, t + 3); c.fromArray(tris, t + 6); if (ray.intersectTriangle(a, b, c, false, hit)) near = Math.min(near, hit.distanceTo(ray.origin)); } }
      occ += (1 - near / R) * (0.4 + d[1] * 0.6);
    }
    return Math.max(0.28, 1 - (occ / dirs.length) * 1.75);
  });
}
const web = {}, stat = []; const exporter = new GLTFExporter();
for (const [group, set] of Object.entries({ rig: M.rig, weapon: M.weapon, prop: M.prop })) {
  web[group] = {};
  for (const [name, slots] of Object.entries(set)) {
    const all = Object.values(slots).flatMap((g) => Array.from(g.getAttribute('position').array));
    const out = {}, lua = [], scene = new T.Group(); scene.name = name; let tc = 0;
    for (const [slot, g0] of Object.entries(slots)) {
      // drop degenerate triangles
      const src = g0.getAttribute('position').array, keep = []; const A = new T.Vector3(), B = new T.Vector3(), C = new T.Vector3();
      for (let i = 0; i < src.length; i += 9) { A.fromArray(src, i); B.fromArray(src, i + 3); C.fromArray(src, i + 6); if (B.clone().sub(A).cross(C.clone().sub(A)).length() > 1e-7) keep.push(...src.slice(i, i + 9)); }
      if (keep.some((v) => !Number.isFinite(v))) throw new Error('NaN in ' + name + '/' + slot);
      let g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(keep, 3));
      g = mergeVertices(toCreasedNormals(g, 0.62), 2e-4);
      const pa = g.getAttribute('position'), na = g.getAttribute('normal'), n = pa.count; if (n > 8000) throw new Error('too dense: ' + name);
      const P = Array.from({ length: n }, (_, i) => new T.Vector3().fromBufferAttribute(pa, i)), N = P.map((_, i) => new T.Vector3().fromBufferAttribute(na, i).normalize());
      const ao = slot.endsWith('Neon') || /^(eye|glow|core)$/.test(slot) ? P.map(() => 1) : bakeAO(all, P, N);
      g.computeBoundingBox(); const bb = g.boundingBox, c = bb.getCenter(new T.Vector3()), s = bb.getSize(new T.Vector3()).max(new T.Vector3(0.01, 0.01, 0.01));
      const qz = (v, a) => Math.round(((v - bb.min[a]) / s[a]) * 8099);
      const v = P.map((p) => enc2(qz(p.x, 'x')) + enc2(qz(p.y, 'y')) + enc2(qz(p.z, 'z'))).join(''), idx = Array.from(g.index.array), f = idx.map(enc2).join(''), o = ao.map((x) => ABC[Math.round(x * 15)]).join('');
      const r = (x) => +x.toFixed(4);
      lua.push(`{slot="${slot}",c={${r(c.x)},${r(c.y)},${r(c.z)}},s={${r(s.x)},${r(s.y)},${r(s.z)}},v="${v}",f="${f}",o="${o}"}`);
      out[slot] = { p: Array.from(pa.array, (x) => +x.toFixed(3)), i: idx, o: ao.map((x) => +x.toFixed(2)) }; tc += idx.length / 3;
      const col = new Float32Array(n * 3); ao.forEach((x, i) => col.fill(x, i * 3, i * 3 + 3)); g.setAttribute('color', new T.BufferAttribute(col, 3));
      const hex = /^[0-9a-f]{6}\|/.test(slot) ? '#' + slot.slice(0, 6) : { cloth: '#4a5a62', dark: '#2c363c', metal: '#94907f', trim: '#b89a5c', gold: '#b89a5c', skin: '#b08a70', eye: '#8cebdc', glow: '#8cebdc', leather: '#463224', grip: '#3a2a22', bone: '#d6cdb8', veil: '#e2d8c8', blade: '#c4ccd6', stone: '#7e7e76', fur: '#60747c', pale: '#b0c8c8', saddle: '#5c322c' }[slot] || { mane: '#6f7a8a', horns: '#8a7660', moss: '#5c7c5a', plume: '#f0705c', cape: '#245c62', core: '#5ce8d4', leafA: '#ce6854', leafB: '#e28a62' }[slot] || '#888';
      const mt = new T.MeshStandardMaterial({ color: hex, vertexColors: true, roughness: 0.7 }); mt.name = slot; if (/Neon|eye|glow|core/.test(slot)) mt.emissive.set(hex); const m = new T.Mesh(g, mt); m.name = name + '_' + slot.replace('|', '_'); scene.add(m);
    }
    fs.writeFileSync(`${luaDir}/${group}_${name}.luau`, `-- generated by tools/assets/build.mjs\nreturn {${lua.join(',')}}\n`);
    fs.writeFileSync(`${glb}/${group}_${name}.glb`, Buffer.from(await exporter.parseAsync(scene, { binary: true })));
    web[group][name] = out; stat.push([group + '/' + name, tc]);
  }
}
fs.writeFileSync(here + '/web.json', JSON.stringify(web));
console.log(stat.map((s) => s.join(' ')).join(', ')); console.log('assets', stat.length, 'tris', stat.reduce((a, s) => a + s[1], 0));
