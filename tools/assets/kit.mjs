// Small modelling kit on top of three.js. Units = studs, forward = -Z.
import * as T from 'three';
import { ConvexGeometry } from 'three/examples/jsm/geometries/ConvexGeometry.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
export { T };
export const D = Math.PI / 180;
export const rng = (s) => () => { s = (s + 0x6d2b79f5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const clean = (g) => { g = g.index ? g.toNonIndexed() : g; const o = new T.BufferGeometry(); o.setAttribute('position', g.getAttribute('position').clone()); return o; };
export const join = (...gs) => mergeGeometries(gs.flat(9).filter(Boolean).map(clean));
export const at = (g, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, s = 1) => {
  const m = new T.Matrix4().compose(new T.Vector3(x, y, z), new T.Quaternion().setFromEuler(new T.Euler(rx * D, ry * D, rz * D, 'YXZ')), Array.isArray(s) ? new T.Vector3(...s) : new T.Vector3(s, s, s));
  const o = clean(g).applyMatrix4(m);
  if (m.determinant() < 0) flip(o);
  return o;
};
export function flip(g) { const a = g.getAttribute('position').array; for (let i = 0; i < a.length; i += 9) for (let k = 0; k < 3; k++) { const t = a[i + 3 + k]; a[i + 3 + k] = a[i + 6 + k]; a[i + 6 + k] = t; } return g; }
export const mirror = (g) => at(g, 0, 0, 0, 0, 0, 0, [-1, 1, 1]);
export const both = (g) => join(g, mirror(g));
export const box = (w, h, d, b = Math.min(w, h, d) * 0.18) => { // chamfered
  const p = []; w /= 2; h /= 2; d /= 2;
  for (const x of [-1, 1]) for (const y of [-1, 1]) for (const z of [-1, 1]) p.push(new T.Vector3(x * w, y * (h - b), z * (d - b)), new T.Vector3(x * (w - b), y * h, z * (d - b)), new T.Vector3(x * (w - b), y * (h - b), z * d));
  return new ConvexGeometry(p);
};
export const lathe = (prof, seg = 14, sx = 1, sz = 1) => at(new T.LatheGeometry(prof.map(([r, y]) => new T.Vector2(Math.max(r, 0.0001), y)), seg), 0, 0, 0, 0, 0, 0, [sx, 1, sz]);
// lathe expects bottom-to-top profile for outward faces
export const ball = (r, d = 1) => new T.IcosahedronGeometry(r, d);
export const cone = (r, h, seg = 6) => new T.ConeGeometry(r, h, seg);
export const ring = (r, t, seg = 18, ts = 6) => new T.TorusGeometry(r, t, ts, seg);
export function tube(pts, radii, seg = 6) { // tapered, capped sweep
  pts = pts.map((p) => new T.Vector3(...p));
  const R = (i) => (Array.isArray(radii) ? radii[i] : radii);
  const rings = []; let n = new T.Vector3(1, 0, 0.13);
  pts.forEach((p, i) => {
    const t = (pts[i + 1] || p).clone().sub(pts[i - 1] || p).normalize();
    n.sub(t.clone().multiplyScalar(n.dot(t))).normalize();
    const b = t.clone().cross(n);
    rings.push(Array.from({ length: seg }, (_, k) => { const a = (k / seg) * Math.PI * 2; return p.clone().addScaledVector(n, Math.cos(a) * R(i)).addScaledVector(b, Math.sin(a) * R(i)); }));
  });
  const v = []; const tri = (...a) => a.forEach((q) => v.push(q.x, q.y, q.z));
  for (let i = 0; i < rings.length - 1; i++) for (let k = 0; k < seg; k++) { const a = rings[i][k], b = rings[i][(k + 1) % seg], c = rings[i + 1][k], d = rings[i + 1][(k + 1) % seg]; tri(a, b, d); tri(a, d, c); }
  for (let k = 0; k < seg; k++) { tri(pts[0], rings[0][(k + 1) % seg], rings[0][k]); const e = rings.length - 1; tri(pts[e], rings[e][k], rings[e][(k + 1) % seg]); }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(v, 3)); return g;
}
export const curve = (pts, n) => new T.CatmullRomCurve3(pts.map((p) => new T.Vector3(...p))).getPoints(n).map((p) => p.toArray());
export const taper = (a, b, n) => Array.from({ length: n + 1 }, (_, i) => a + (b - a) * (i / n));
export function plate(pts, depth, bevel = 0.03) { // 2D outline in XY, extruded on Z, centred
  const s = new T.Shape(pts.map(([x, y]) => new T.Vector2(x, y)));
  const g = new T.ExtrudeGeometry(s, { depth: Math.max(depth - bevel * 2, 0.001), bevelEnabled: true, bevelThickness: bevel, bevelSize: bevel, bevelOffset: -bevel, bevelSegments: 1, curveSegments: 4 });
  return at(g, 0, 0, -depth / 2 + bevel);
}
export function blade(pts, thick) { // sharp-edged blade: outline to a raised spine. pts = [y along, front, back]
  const v = []; const t = (...a) => a.forEach((q) => v.push(...q));
  for (let i = 0; i < pts.length - 1; i++) {
    const [y0, f0, b0] = pts[i], [y1, f1, b1] = pts[i + 1];
    const e = i === pts.length - 2 ? 0 : 1, m0 = (f0 + b0) / 2, m1 = (f1 + b1) / 2, th = thick / 2;
    for (const s of [1, -1]) {
      const F0 = [f0, y0, 0], F1 = [f1, y1, 0], B0 = [b0, y0, 0], B1 = [b1, y1, 0], M0 = [m0, y0, th * s], M1 = [m1, y1, th * s * e];
      const q = (a, b, c, d) => (s > 0 ? (t(a, b, c), t(a, c, d)) : (t(a, c, b), t(a, d, c)));
      q(M0, F0, F1, M1); q(B0, M0, M1, B1);
    }
  }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(v, 3)); return g;
}
export function sheet(f, nu, nv, th = 0.05) { // cloth: f(u,v)->[x,y,z], given thickness
  const P = []; for (let i = 0; i <= nu; i++) { P.push([]); for (let k = 0; k <= nv; k++) P[i].push(new T.Vector3(...f(i / nu, k / nv))); }
  const N = P.map((r, i) => r.map((p, k) => { const du = P[Math.min(i + 1, nu)][k].clone().sub(P[Math.max(i - 1, 0)][k]), dv = P[i][Math.min(k + 1, nv)].clone().sub(P[i][Math.max(k - 1, 0)]); return du.cross(dv).normalize(); }));
  const A = P.map((r, i) => r.map((p, k) => p.clone().addScaledVector(N[i][k], th / 2))), B = P.map((r, i) => r.map((p, k) => p.clone().addScaledVector(N[i][k], -th / 2)));
  const v = []; const q = (a, b, c, d) => [a, b, c, a, c, d].forEach((p) => v.push(p.x, p.y, p.z));
  for (let i = 0; i < nu; i++) for (let k = 0; k < nv; k++) { q(A[i][k], A[i + 1][k], A[i + 1][k + 1], A[i][k + 1]); q(B[i][k], B[i][k + 1], B[i + 1][k + 1], B[i + 1][k]); }
  for (let i = 0; i < nu; i++) { q(A[i + 1][0], A[i][0], B[i][0], B[i + 1][0]); q(A[i][nv], A[i + 1][nv], B[i + 1][nv], B[i][nv]); }
  for (let k = 0; k < nv; k++) { q(A[0][k], A[0][k + 1], B[0][k + 1], B[0][k]); q(A[nu][k + 1], A[nu][k], B[nu][k], B[nu][k + 1]); }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(v, 3)); return g;
}
export function rough(g, amp, freq = 1, seed = 0) { // coherent displacement (same position -> same offset)
  g = clean(g); const a = g.getAttribute('position').array;
  const h = (x, y, z) => Math.sin(x * 1.7 * freq + seed) * Math.cos(y * 2.1 * freq + seed * 1.3) + Math.sin(z * 1.9 * freq + x * freq + seed * 2.7) * 0.7 + Math.sin((y + z) * 3.7 * freq + seed) * 0.35;
  for (let i = 0; i < a.length; i += 3) { const x = a[i], y = a[i + 1], z = a[i + 2], l = Math.hypot(x, y, z) || 1, k = 1 + (h(x, y, z) * amp) / l; a[i] = x * k; a[i + 1] = y * k; a[i + 2] = z * k; }
  return g;
}
export const warp = (g, f) => { g = clean(g); const a = g.getAttribute('position').array; for (let i = 0; i < a.length; i += 3) { const r = f(a[i], a[i + 1], a[i + 2]); a[i] = r[0]; a[i + 1] = r[1]; a[i + 2] = r[2]; } return g; };
