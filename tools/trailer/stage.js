import * as T from 'three';
const q = new URLSearchParams(location.search), W = +q.get('w') || 1280, H = +q.get('h') || 720;
const J = async (u) => (await fetch(u)).json(), V = (...a) => new T.Vector3(...a);
// ---- brouillard : densité au sol + halo solaire
const fogU = { fogSun: { value: V(0, 1, 0) }, fogGlow: { value: new T.Color() }, fogLow: { value: 0 }, fogBase: { value: 0 } };
T.ShaderChunk.fog_pars_vertex = '#ifdef USE_FOG\nvarying vec3 vW;\n#endif';
T.ShaderChunk.fog_vertex = '#ifdef USE_FOG\n vec4 wq=vec4(transformed,1.);\n#ifdef USE_INSTANCING\n wq=instanceMatrix*wq;\n#endif\n vW=(modelMatrix*wq).xyz;\n#endif';
T.ShaderChunk.fog_pars_fragment = '#ifdef USE_FOG\nuniform vec3 fogColor;uniform float fogDensity;uniform vec3 fogSun,fogGlow;uniform float fogLow,fogBase;varying vec3 vW;\n#endif';
T.ShaderChunk.fog_fragment = `#ifdef USE_FOG
 vec3 fr=vW-cameraPosition;float fd=length(fr);fr/=fd;
 float low=exp(-max(0.,vW.y-fogBase)*.045)*fogLow;
 float ff=1.-exp(-pow(fd*fogDensity,1.35)-fd*low*.004);
 float sg=pow(max(0.,dot(fr,fogSun)),7.);
 gl_FragColor.rgb=mix(gl_FragColor.rgb,fogColor+fogGlow*sg,clamp(ff,0.,1.));
#endif`;
const hook = (m) => { m.onBeforeCompile = (s) => Object.assign(s.uniforms, fogU); return m; };
const r = new T.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true }); r.setPixelRatio(1); r.setSize(W, H, false);
r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap; document.body.prepend(r.domElement);
const s = new T.Scene(), cam = new T.PerspectiveCamera(50, W / H, 0.4, 7000); s.fog = new T.FogExp2(0, 0.001);
const hemi = new T.HemisphereLight(0xffffff, 0x444444, 1), sun = new T.DirectionalLight(0xffffff, 3), rim = new T.DirectionalLight(0xffffff, 0), fill = new T.DirectionalLight(0xffffff, 0), key = new T.PointLight(0xffffff, 0, 60, 1.6);
sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.05; s.add(hemi, sun, sun.target, rim, rim.target, fill, fill.target, key);
// ---- matières
const ROUGH = { Metal: 0.36, CorrodedMetal: 0.62, Glass: 0.18, Glacier: 0.25, SmoothPlastic: 0.5, Marble: 0.35 }, METAL = { Metal: 0.55, CorrodedMetal: 0.35 };
const mats = new Map();
function mat(name, opt = {}) {
  const k = name + JSON.stringify(opt); let m = mats.get(k); if (m) return m;
  if (name === 'Neon') m = new T.MeshBasicMaterial({ color: 0xffffff, ...opt });
  else m = new T.MeshStandardMaterial({ color: 0xffffff, roughness: ROUGH[name] ?? 0.86, metalness: METAL[name] ?? 0, vertexColors: true, side: T.DoubleSide, ...opt });
  hook(m); mats.set(k, m); return m;
}
const white = (g) => { g.setAttribute('color', new T.BufferAttribute(new Float32Array(g.attributes.position.count * 3).fill(1), 3)); return g; };
const PR = { P: white(new T.BoxGeometry(1, 1, 1)), B: white(new T.SphereGeometry(0.5, 14, 10)), C: white(new T.CylinderGeometry(0.5, 0.5, 1, 14).rotateZ(Math.PI / 2)) }; PR.E = PR.B;
{ const v = [[-.5, -.5, -.5], [.5, -.5, -.5], [.5, -.5, .5], [-.5, -.5, .5], [-.5, .5, .5], [.5, .5, .5]], f = [[0, 1, 2], [0, 2, 3], [3, 2, 5], [3, 5, 4], [0, 4, 5], [0, 5, 1], [0, 3, 4], [1, 5, 2]], a = []; for (const t of f) for (const i of t) a.push(...v[i]); const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(a, 3)); g.computeVertexNormals(); PR.W = white(g); }
const web = await J('/assets/web.json'), geos = new Map();
function geo(group, name, slot, flip) { // géométrie recentrée, taille brute dans userData
  const k = group + name + slot + flip; let g = geos.get(k); if (g) return g;
  const d = web[group][name][slot], p = Float32Array.from(d.p), idx = d.i.slice(); g = new T.BufferGeometry();
  if (flip) { for (let i = 0; i < p.length; i += 3) p[i] *= -1; for (let i = 0; i < idx.length; i += 3) [idx[i + 1], idx[i + 2]] = [idx[i + 2], idx[i + 1]]; }
  g.setAttribute('position', new T.BufferAttribute(p, 3)); g.setIndex(idx); g.computeBoundingBox(); const c = g.boundingBox.getCenter(V()); g.userData = { c, s: g.boundingBox.getSize(V()).max(V(.01, .01, .01)) };
  g.translate(-c.x, -c.y, -c.z); g.computeVertexNormals(); const col = new Float32Array(p.length); d.o.forEach((o, i) => col.fill(o * o * 0.35 + o * 0.65, i * 3, i * 3 + 3)); g.setAttribute('color', new T.BufferAttribute(col, 3)); geos.set(k, g); return g;
}
const m4 = (f, z) => new T.Matrix4().set(f[3] * z[0], f[4] * z[1], f[5] * z[2], f[0], f[6] * z[0], f[7] * z[1], f[8] * z[2], f[1], f[9] * z[0], f[10] * z[1], f[11] * z[2], f[2], 0, 0, 0, 1);
const lin = (c, k = 1) => new T.Color().setRGB(...c, T.SRGBColorSpace).multiplyScalar(k);
function batch(list) { // [geo, matName, matrix, color, alpha] -> instances par cellule de 260 studs (culling)
  const g = new Map();
  for (const e of list) { const p = e[2].elements, big = p[13] > 150 || Math.abs(p[12]) < 260 && Math.abs(p[14]) < 260, k = [e[0].uuid, e[1], e[4], big ? 'c' : Math.round(p[12] / 300) + ',' + Math.round(p[14] / 300)].join('|'); (g.get(k) || g.set(k, []).get(k)).push(e); }
  for (const L of g.values()) { const [G, n, , , a] = L[0], im = new T.InstancedMesh(G, mat(n, a < 1 ? { transparent: true, opacity: a, depthWrite: false } : {}), L.length); L.forEach((e, i) => { im.setMatrixAt(i, e[2]); im.setColorAt(i, e[3]); }); im.castShadow = n !== 'Neon' && a === 1; im.receiveShadow = n !== 'Neon'; im.computeBoundingSphere(); s.add(im); }
}
// ---- île
const world = await J('/world.json'), list = [];
for (const p of world.parts) { const z = p[0] === 'B' ? Array(3).fill(Math.min(...p[1])) : p[1]; list.push([PR[p[0]], p[4], m4(p[2], z), lin(p[3], p[4] === 'Neon' ? 1.35 : 1), 1 - p[5]]); }
for (const [n, at, z, slots] of world.skins) for (const slot in slots) { const g = geo('prop', n, slot, false), c = g.userData.c, m = m4(at, z).multiply(new T.Matrix4().makeTranslation(c.x, c.y, c.z)); list.push([g, slots[slot][1], m, lin(slots[slot][0], slots[slot][1] === 'Neon' ? 1.35 : 1), 1]); }
batch(list);
const N = world.n, st = world.step, hash = (x, y) => { const v = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return v - Math.floor(v); };
const hAt = (x, z) => { const a = x / st + N / 2, b = z / st + N / 2, i = Math.floor(a), j = Math.floor(b); if (i < 0 || j < 0 || i >= N - 1 || j >= N - 1) return -20; const u = a - i, v = b - j, h = (x, y) => world.h[x * N + y]; return (h(i, j) * (1 - v) + h(i, j + 1) * v) * (1 - u) + (h(i + 1, j) * (1 - v) + h(i + 1, j + 1) * v) * u; };
{ const g = new T.BufferGeometry(), pos = new Float32Array(N * N * 3), col = new Float32Array(N * N * 3), idx = [], c = new T.Color();
  for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) { const k = i * N + j, x = (i - N / 2) * st, z = (j - N / 2) * st; pos.set([x, world.h[k] < -14 ? -40 : world.h[k], z], k * 3); c.setHex(world.c[k], T.SRGBColorSpace); const v = 0.78 + hash(i, j) * 0.2 + 0.16 * Math.sin(x * 0.021 + Math.sin(z * 0.017) * 2); col.set([c.r * v, c.g * v, c.b * v], k * 3); if (i < N - 1 && j < N - 1) { const a = k, b = a + 1, e = a + N; idx.push(a, b, e, b, e + 1, e); } }
  g.setAttribute('position', new T.BufferAttribute(pos, 3)); g.setAttribute('color', new T.BufferAttribute(col, 3)); g.setIndex(idx); g.computeVertexNormals();
  const m = new T.MeshStandardMaterial({ vertexColors: true, roughness: 1 }); m.onBeforeCompile = (sh) => { Object.assign(sh.uniforms, fogU); sh.fragmentShader = sh.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
   {vec2 p=vW.xz;float n=0.,a=.5;for(int i=0;i<4;i++){vec2 q=floor(p),f=fract(p);f=f*f*(3.-2.*f);
    #define HH(v) fract(sin(dot(v,vec2(127.1,311.7)))*43758.5453)
    n+=a*mix(mix(HH(q),HH(q+vec2(1,0)),f.x),mix(HH(q+vec2(0,1)),HH(q+vec2(1,1)),f.x),f.y);p=p*2.13+7.;a*=.5;}
    diffuseColor.rgb*=.62+.75*n;}`); };
  const t = new T.Mesh(g, m); t.receiveShadow = true; s.add(t); }
// ---- mer
const uT = { value: 0 }, sea = new T.Mesh(new T.PlaneGeometry(14000, 14000).rotateX(-Math.PI / 2), hook(new T.MeshStandardMaterial({ color: 0x1c4a55, roughness: 0.22, metalness: 0.2 })));
sea.material.onBeforeCompile = (sh) => { Object.assign(sh.uniforms, fogU, { uT, sunC: { value: sun.color } }); sh.fragmentShader = 'uniform float uT;\n' + sh.fragmentShader.replace('#include <normal_fragment_begin>', `#include <normal_fragment_begin>
 {vec2 p=vW.xz;float d=length(vW-cameraPosition),k=1./(1.+d*.006);vec2 g=vec2(0);float f=.07,a=.5;for(int i=0;i<6;i++){float an=float(i)*1.9+.4;vec2 dr=vec2(cos(an),sin(an));g+=dr*cos(dot(p,dr)*f+uT*(1.+f*6.)+sin(dot(p,dr.yx)*f*.7))*a;f*=1.9;a*=.72;}
 normal=normalize((viewMatrix*vec4(normalize(vec3(g.x*.22*k,1.,g.y*.22*k)),0.)).xyz);}`); };
s.add(sea);
// ---- herbe autour du sujet
const blade = new T.BufferGeometry(); { const a = [], c = [], n = []; for (const [w, ry] of [[.17, 0], [.14, 1.3], [.15, 2.4]]) { const x = Math.cos(ry), z = Math.sin(ry); for (const [sx, y, l, k] of [[-1, 0, 0, .35], [1, 0, 0, .35], [.5, .62, .12, .8], [-1, 0, 0, .35], [.5, .62, .12, .8], [-.5, .62, .12, .8], [-.5, .62, .12, .8], [.5, .62, .12, .8], [0, 1.15, .4, 1.25]]) { a.push(sx * w * x + l * z + x * .2, y, sx * w * z - l * x + z * .2); c.push(k, k, k); n.push(0, 1, 0); } } blade.setAttribute('position', new T.Float32BufferAttribute(a, 3)); blade.setAttribute('color', new T.Float32BufferAttribute(c, 3)); blade.setAttribute('normal', new T.Float32BufferAttribute(n, 3)); }
const GN = 15000, grass = new T.InstancedMesh(blade, new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.9, side: T.DoubleSide }), GN); grass.receiveShadow = true; grass.frustumCulled = false; s.add(grass);
grass.material.onBeforeCompile = (sh) => { Object.assign(sh.uniforms, fogU, { uT }); sh.vertexShader = 'uniform float uT;\n' + sh.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
 {vec3 o=instanceMatrix[3].xyz;transformed*=smoothstep(3.5,9.,distance(o,cameraPosition));float w=sin(uT*2.1+o.x*.11+o.z*.07)*.5+sin(uT*4.7+o.x*.6)*.16+.45;transformed.x+=w*position.y*position.y*.55;}`); };
let gKey = '';
function plant(cx, cz, R) { const k = [cx, cz, R].map(Math.round).join(); if (k === gKey) return; gKey = k; const m = new T.Matrix4(), qn = new T.Quaternion(), up = V(0, 1, 0), c = new T.Color(); let n = 0;
  for (let i = 0; i < GN * 2 && n < GN; i++) { const a = i * 2.39996, d = Math.sqrt(i / (GN * 2)) * R, x = cx + Math.cos(a) * d + hash(i, 1), z = cz + Math.sin(a) * d + hash(i, 2), ci = Math.round(x / st + N / 2) * N + Math.round(z / st + N / 2); if (!world.g[ci] || hAt(x, z) < 1) continue;
    const l = 0.55 + hash(i, 3) * 0.75; qn.setFromAxisAngle(up, hash(i, 4) * 6.28); m.compose(V(x, hAt(x, z) - 0.1, z), qn, V(1.15, l, 1.15)); grass.setMatrixAt(n, m); c.setHex(world.c[ci], T.SRGBColorSpace).multiplyScalar(1.1 + hash(i, 5) * 0.8); grass.setColorAt(n, c); n++; }
  grass.count = n; grass.instanceMatrix.needsUpdate = true; if (grass.instanceColor) grass.instanceColor.needsUpdate = true; }
// ---- ciel
const skyU = { top: { value: new T.Color() }, hor: { value: new T.Color() }, sunC: { value: new T.Color() }, sunD: { value: V() }, uT, stars: { value: 0 }, cl: { value: 0.5 } };
const sky = new T.Mesh(new T.SphereGeometry(5500, 32, 20), new T.ShaderMaterial({ side: T.BackSide, depthWrite: false, fog: false, uniforms: skyU, vertexShader: 'varying vec3 d;void main(){d=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `varying vec3 d;uniform vec3 top,hor,sunC,sunD;uniform float uT,stars,cl;float h2(vec2 v){return fract(sin(dot(v,vec2(127.1,311.7)))*43758.5453);}
 float ns(vec2 p){vec2 q=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(q),h2(q+vec2(1,0)),f.x),mix(h2(q+vec2(0,1)),h2(q+vec2(1,1)),f.x),f.y);}
 float fb(vec2 p){float a=.5,n=0.;for(int i=0;i<5;i++){n+=a*ns(p);p=mat2(1.6,1.2,-1.2,1.6)*p;a*=.5;}return n;}
 void main(){vec3 v=normalize(d);float y=max(v.y,0.);float s=max(0.,dot(v,sunD));vec3 c=mix(hor,top,pow(y,.48));c+=sunC*(pow(s,6.)*.28+pow(s,60.)*.7+smoothstep(.9994,.9997,s)*7.);
 vec2 p=v.xz/(v.y+.13)*.9+uT*.012;float k=fb(p+fb(p*1.7)*.8);float a=smoothstep(1.-cl,1.28-cl,k)*smoothstep(0.02,.2,v.y);vec3 lit=mix(top*.75+hor*.15,hor*.8+sunC*(.35+pow(s,4.)*1.1),smoothstep(.75,.35,k));c=mix(c,lit,a*.85);
 vec2 g=floor(v.xz/(v.y+.3)*210.);c+=stars*step(.9965,h2(g))*h2(g+3.)*smoothstep(.05,.4,v.y)*(1.-a);gl_FragColor=vec4(c,1.);}` })); sky.frustumCulled = false; s.add(sky);
// ---- particules (sans état : f(t))
const PN = 1400, pg = new T.BufferGeometry(); { const a = new Float32Array(PN * 3); for (let i = 0; i < PN; i++) a.set([hash(i, 1), hash(i, 2), hash(i, 3)], i * 3); pg.setAttribute('position', new T.BufferAttribute(a, 3)); }
const pU = { uT, c: { value: V() }, vel: { value: V() }, box: { value: 40 }, col: { value: new T.Color() }, size: { value: 1 }, px: { value: H } };
const dust = new T.Points(pg, new T.ShaderMaterial({ transparent: true, depthWrite: false, blending: T.AdditiveBlending, uniforms: pU, vertexShader: `uniform float uT,box,size,px;uniform vec3 c,vel;varying float a;void main(){vec3 p=position*box+vel*uT*(.6+position.y*.8);p+=vec3(sin(uT*1.3+position.x*40.),cos(uT+position.z*30.)*.5,sin(uT*.9+position.y*50.))*.8;p=mod(p-c+box*.5,box)-box*.5+c;vec4 m=viewMatrix*vec4(p,1.);a=smoothstep(box*.5,box*.3,length(p-c))*smoothstep(.6,3.,-m.z)*(.4+.6*fract(position.x*91.));gl_Position=projectionMatrix*m;gl_PointSize=size*px*(.5+fract(position.z*57.))/-m.z;}`, fragmentShader: 'uniform vec3 col;varying float a;void main(){float d=length(gl_PointCoord-.5);gl_FragColor=vec4(col*a*smoothstep(.5,.0,d),1.);}' })); dust.frustumCulled = false; s.add(dust);
// ---- étincelles, ondes, traînées
const SP = 900, spg = new T.BufferGeometry(); spg.setAttribute('position', new T.BufferAttribute(new Float32Array(SP * 6), 3)); spg.setAttribute('color', new T.BufferAttribute(new Float32Array(SP * 6), 3)); const sparks = new T.LineSegments(spg, new T.LineBasicMaterial({ vertexColors: true, blending: T.AdditiveBlending, transparent: true, depthWrite: false, fog: false })); sparks.frustumCulled = false; s.add(sparks);
const puffTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 64; const x = c.getContext('2d'), g = x.createRadialGradient(32, 32, 0, 32, 32, 32); g.addColorStop(0, '#fff'); g.addColorStop(.35, '#fff8'); g.addColorStop(1, '#fff0'); x.fillStyle = g; x.fillRect(0, 0, 64, 64); return new T.CanvasTexture(c); })();
const pool = (n, f) => Array.from({ length: n }, () => { const m = f(); m.visible = false; s.add(m); return m; });
const flashes = pool(10, () => new T.Sprite(new T.SpriteMaterial({ map: puffTex, blending: T.AdditiveBlending, depthWrite: false, fog: false }))), puffs = pool(90, () => new T.Sprite(new T.SpriteMaterial({ map: puffTex, depthWrite: false, fog: false })));
const rings = pool(8, () => new T.Mesh(new T.RingGeometry(0.86, 1, 64).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, fog: false })));
const trailM = new T.MeshBasicMaterial({ vertexColors: true, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, fog: false }), trails = pool(6, () => { const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(new Float32Array(240 * 3), 3)); g.setAttribute('color', new T.BufferAttribute(new Float32Array(240 * 3), 3)); const m = new T.Mesh(g, trailM); m.frustumCulled = false; return m; });
// ---- post
const RT = (w, h, o = {}) => new T.WebGLRenderTarget(w, h, { type: T.HalfFloatType, ...o }), rt = RT(W, H, { samples: +q.get('aa') || 4 }), bw = W >> 2, bh = H >> 2, b1 = RT(bw, bh), b2 = RT(bw, bh), b3 = RT(bw >> 1, bh >> 1), b4 = RT(bw >> 1, bh >> 1);
const fsC = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1), fs = new T.Mesh(new T.PlaneGeometry(2, 2)), fsS = new T.Scene(); fsS.add(fs);
const pass = (u, f) => new T.ShaderMaterial({ uniforms: u, depthTest: false, depthWrite: false, vertexShader: 'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}', fragmentShader: 'varying vec2 u;\n' + f });
const bright = pass({ t: { value: rt.texture } }, 'uniform sampler2D t;void main(){vec3 c=min(texture2D(t,u).rgb,vec3(12.));float l=max(c.r,max(c.g,c.b));gl_FragColor=vec4(c*smoothstep(.85,1.9,l),1.);}');
const blur = pass({ t: { value: null }, d: { value: new T.Vector2() } }, 'uniform sampler2D t;uniform vec2 d;void main(){vec3 c=vec3(0);float w=0.;for(int i=-6;i<=6;i++){float k=exp(-float(i*i)/14.);c+=texture2D(t,u+d*float(i)).rgb*k;w+=k;}gl_FragColor=vec4(c/w,1.);}');
const fin = pass({ t: { value: rt.texture }, a: { value: b1.texture }, b: { value: b3.texture }, uT, fade: { value: 1 }, exp: { value: 1 }, sat: { value: 1 }, lift: { value: new T.Color(0, 0, 0) }, sp: { value: V() }, ray: { value: 0 }, white: { value: 0 }, ab: { value: 0 } }, `uniform sampler2D t,a,b;uniform float uT,fade,exp,sat,ray,white,ab;uniform vec3 lift,sp;
 vec3 aces(vec3 x){x*=.62;return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
 void main(){vec2 o=(u-.5)*ab*dot(u-.5,u-.5);vec3 c=vec3(texture2D(t,u+o).r,texture2D(t,u).g,texture2D(t,u-o).b);c+=texture2D(a,u).rgb*.55+texture2D(b,u).rgb*.75;
 if(ray>0.){vec2 d=(sp.xy-u)/22.;vec2 p=u;vec3 g=vec3(0);float k=1.;for(int i=0;i<22;i++){p+=d;g+=texture2D(b,p).rgb*k;k*=.93;}c+=g*ray/22.;}
 c=aces(c*exp);c=pow(c,vec3(1./2.2));float l=dot(c,vec3(.3,.59,.11));c=mix(vec3(l),c,sat);c=mix(c,c*c*(3.-2.*c),.32);c+=lift*(1.-l);
 vec2 q=u-.5;c*=1.-dot(q,q)*.95;c+=(fract(sin(dot(u*vec2(1920.,1080.)+fract(uT)*71.,vec2(12.9898,78.233)))*43758.5)-.5)*.026;gl_FragColor=vec4(mix(c,vec3(1.,.97,.9),white)*fade,1.);}`);
const run = (m, to) => { fs.material = m; r.setRenderTarget(to); r.render(fsS, fsC); };
// ---- film
const film = q.get('film') ? await J(q.get('film')) : { shots: [] };
for (const x of film.shots) for (const k of ['actors', 'fx', 'text', 'trails', 'snd']) if (!Array.isArray(x[k])) x[k] = []; // Luau : table vide = {}
const txt = document.createElement('div'); txt.id = 't'; document.body.append(txt); await Promise.all([document.fonts.load('40px G'), document.fonts.load('20px J')]);
let cur = -1, actors = [];
function setShot(i) { if (cur === i) return; cur = i; for (const a of actors) s.remove(a.g); actors = film.shots[i].actors.map((a) => { const g = new T.Group(); g.matrixAutoUpdate = false; const ms = a.parts.map((p) => { const [, grp, name, fl, slot] = p[0].match(/^(\w+?)_(\w+)(~?):(.+)$/); const G = geo(grp, name, slot, !!fl), z = G.userData.s, neon = p[3] === 'Neon', m = new T.Mesh(G, mat(p[3], { color: lin(p[2], neon ? 2.1 : 1).getHex(T.LinearSRGBColorSpace) }).clone()); hook(m.material); m.material.color.copy(lin(p[2], neon ? 2.1 : 1)); m.userData.k = [p[1][0] / z.x, p[1][1] / z.y, p[1][2] / z.z]; m.castShadow = !neon; m.receiveShadow = !neon; m.frustumCulled = false; m.matrixAutoUpdate = false; g.add(m); return m; }); s.add(g); return { g, ms, a }; }); }
const hx = (h) => new T.Color(h), qa = new T.Quaternion(), ease = (x) => { x = Math.min(1, Math.max(0, x)); return x * x * (3 - 2 * x); };
function look(o) { // ambiance
  const d = V(...(o.sunD || [-0.6, 0.28, -0.7])).normalize(); skyU.sunD.value.copy(d); fogU.fogSun.value.copy(d); skyU.top.value.copy(hx(o.top)); skyU.hor.value.copy(hx(o.hor)); skyU.sunC.value.copy(hx(o.sunC)).multiplyScalar(o.disc ?? 1); skyU.stars.value = o.stars || 0; skyU.cl.value = o.cl ?? 0.5;
  s.fog.color.copy(hx(o.fogC || o.hor)); s.fog.density = o.fog ?? 0.0008; fogU.fogGlow.value.copy(hx(o.sunC)).multiplyScalar(o.glow ?? 0.5); fogU.fogLow.value = o.low ?? 0.5; fogU.fogBase.value = o.base ?? 0;
  sun.color.copy(hx(o.sunC)); sun.intensity = o.sunI ?? 3.4; hemi.color.copy(hx(o.top)).lerp(hx('#ffffff'), 0.35); hemi.groundColor.copy(hx(o.hor)).multiplyScalar(0.6); hemi.intensity = o.amb ?? 1.5; rim.color.copy(hx(o.rimC || '#9fd8e8')); rim.intensity = o.rim ?? 1.2; fill.color.copy(hx(o.hor)).lerp(hx('#ffffff'), 0.5); fill.intensity = o.fill ?? 1.1; sea.material.color.set(o.sea || '#173e4a');
  fin.uniforms.exp.value = o.exp ?? 1; fin.uniforms.sat.value = o.sat ?? 1.08; fin.uniforms.lift.value.copy(hx(o.lift || '#04070c')); fin.uniforms.ray.value = o.ray ?? 0.8; pU.col.value.copy(hx(o.pc || '#ffd9a0')).multiplyScalar(o.pi ?? 0.8); pU.vel.value.set(...(o.pv || [2, 0.3, 1])); pU.size.value = o.ps ?? 0.05; pU.box.value = o.pb ?? 46; }
window.still = (o, p, t, fov = 50) => { for (const a of actors) s.remove(a.g); actors = []; cur = -1; txt.innerHTML = ''; look(o); uT.value = o.t || 0; view(p, t, fov, 0, o); draw(); };
function view(p, t, fov, roll, o) { cam.fov = fov; cam.updateProjectionMatrix(); cam.position.set(...p); cam.up.set(Math.sin(roll), Math.cos(roll), 0); cam.lookAt(...t); cam.updateMatrixWorld(); sky.position.copy(cam.position);
  const F = o.focus ? V(...o.focus) : V(...t), R = o.sh || 60, C = sun.shadow.camera; C.left = C.bottom = -R; C.right = C.top = R; C.near = 1; C.far = R * 8; C.updateProjectionMatrix(); sun.target.position.copy(F); sun.position.copy(F).addScaledVector(skyU.sunD.value, R * 4);
  const f = V(...t).sub(cam.position).setY(0).normalize(); rim.target.position.copy(F); rim.position.copy(F).addScaledVector(f, 30).add(V(-f.z * 14, 16, f.x * 14)); fill.target.position.copy(F); fill.position.copy(F).addScaledVector(f, -20).add(V(f.z * 14, 12, -f.x * 14)); pU.c.value.copy(cam.position).addScaledVector(f, pU.box.value * 0.35);
  if (o.grass !== 0) { const R2 = o.grass || 75, g = o.gc || [Math.round((cam.position.x + f.x * R2 * 0.55) / 24) * 24, Math.round((cam.position.z + f.z * R2 * 0.55) / 24) * 24]; grass.visible = true; plant(g[0], g[1], R2); } else grass.visible = false;
  const sp = skyU.sunD.value.clone().multiplyScalar(1000).add(cam.position).project(cam); fin.uniforms.sp.value.set(sp.x * .5 + .5, sp.y * .5 + .5, 0); if (sp.z > 1 || Math.abs(sp.x) > 1.5 || Math.abs(sp.y) > 1.5) fin.uniforms.ray.value = 0; }
function draw() { r.toneMapping = T.NoToneMapping; r.setRenderTarget(rt); r.render(s, cam); r.shadowMap.autoUpdate = false; run(bright, b1); for (let i = 0; i < 2; i++) { blur.uniforms.t.value = b1.texture; blur.uniforms.d.value.set((1 + i) / bw, 0); run(blur, b2); blur.uniforms.t.value = b2.texture; blur.uniforms.d.value.set(0, (1 + i) / bh); run(blur, b1); } blur.uniforms.t.value = b1.texture; blur.uniforms.d.value.set(3 / bw, 0); run(blur, b4); blur.uniforms.t.value = b4.texture; blur.uniforms.d.value.set(0, 3 / bh); run(blur, b3); blur.uniforms.t.value = b3.texture; blur.uniforms.d.value.set(5 / bw, 0); run(blur, b4); blur.uniforms.t.value = b4.texture; blur.uniforms.d.value.set(0, 5 / bh); run(blur, b3); run(fin, null); r.shadowMap.autoUpdate = true; }
function fx(sh, t, f) {
  const P = spg.attributes.position.array, C = spg.attributes.color.array; let n = 0, fi = 0, pi = 0, ri = 0, w = 0; for (const x of [...flashes, ...puffs, ...rings, ...trails]) x.visible = false;
  for (const e of sh.fx || []) { const a = t - e.t; if (a < 0 || a > 2.4) continue; const c = hx(e.c || '#ffd08a'), k = e.k || 1, p = e.p;
    if (e.e === 'hit') { if (a < 0.7) for (let i = 0; i < 46 * k && n < SP; i++) { const th = hash(i, e.t) * 6.28, ph = hash(i, e.t + 1) * 1.7 - 0.5, v = (9 + hash(i, e.t + 2) * 26) * k, L = 0.35 + hash(i, 7) * 0.35; if (a > L) continue; const d = [Math.cos(th) * Math.cos(ph) * v, Math.sin(ph) * v + 5, Math.sin(th) * Math.cos(ph) * v], q = (z) => [p[0] + d[0] * z, p[1] + d[1] * z - 22 * z * z, p[2] + d[2] * z], z = 1 - a / L; P.set(q(a), n * 6); P.set(q(Math.max(0, a - 0.035)), n * 6 + 3); C.set([c.r * 5 * z, c.g * 5 * z, c.b * 5 * z, 0, 0, 0], n * 6); n++; } if (a < 0.16 && fi < 10) { const m = flashes[fi++]; m.visible = true; m.position.set(...p); m.scale.setScalar((2 + a * 22) * k); m.material.color.copy(c).multiplyScalar(1.7 * (1 - a / 0.16)); } }
    if (e.e === 'ring' && a < 0.9 && ri < 8) { const m = rings[ri++], z = 1 - a / 0.9; m.visible = true; m.position.set(p[0], p[1] + 0.35, p[2]); m.scale.setScalar(1 + (1 - z * z) * 17 * k); m.material.color.copy(c).multiplyScalar(2.4 * z * z); }
    if ((e.e === 'ring' || e.e === 'dust') && a < 1.6) for (let i = 0; i < 9 * Math.min(2, k) && pi < 90; i++) { const m = puffs[pi++], th = i * 0.7 + hash(i, e.t) , d = (1 - Math.exp(-a * 3)) * (3 + hash(i, 2) * 6) * k, z = 1 - a / 1.6; m.visible = true; m.position.set(p[0] + Math.cos(th) * d, p[1] + 0.6 + a * 1.6, p[2] + Math.sin(th) * d); m.scale.setScalar((1.6 + a * 4) * k); m.material.color.copy(s.fog.color).lerp(hx(e.d || '#a89888'), 0.6); m.material.opacity = 0.34 * z * z; }
    if (e.e === 'white') w = Math.max(w, Math.exp(-a * (e.r || 5)) * k); }
  spg.setDrawRange(0, n * 2); spg.attributes.position.needsUpdate = spg.attributes.color.needsUpdate = true; fin.uniforms.white.value = w; fin.uniforms.ab.value = 0.01 + w * 0.12;
  (sh.trails || []).forEach((tr, i) => { const m = trails[i]; if (!m) return; const p = m.geometry.attributes.position.array, c = m.geometry.attributes.color.array, col = hx(tr.c); let n = 0; for (let j = Math.max(1, f * tr.n - 20); j <= f * tr.n; j++) { const a = tr.p[j - 1], b = tr.p[j]; if (!a || !b) continue; const k = (z) => Math.pow(Math.max(0, 1 - (f * tr.n - z) / 20), 1.7) * 0.9; const Q = [[a, 0, k(j - 1) * .15], [a, 3, k(j - 1)], [b, 3, k(j)], [a, 0, k(j - 1) * .15], [b, 3, k(j)], [b, 0, k(j) * .15]]; for (const [v, o, z] of Q) { p.set(v.slice(o, o + 3), n * 3); c.set([col.r * z, col.g * z, col.b * z], n * 3); n++; } } m.geometry.setDrawRange(0, n); m.geometry.attributes.position.needsUpdate = m.geometry.attributes.color.needsUpdate = true; m.visible = n > 0; }); }
window.frame = (i, f) => { const sh = film.shots[i], t = f / film.fps; setShot(i); look(sh.mood); uT.value = (sh.t0 || 0) + t; const c = sh.cam[f];
  if (sh.focusA !== undefined) sh.mood.focus = c.slice(3, 6); view(c.slice(0, 3), c.slice(3, 6), c[6], c[7] || 0, sh.mood);
  for (const { ms, a } of actors) { const F = a.f[f]; ms.forEach((m, j) => { const o = j * 7, k = m.userData.k; qa.set(F[o + 3], F[o + 4], F[o + 5], F[o + 6]); m.matrix.compose(V(F[o], F[o + 1], F[o + 2]), qa, V(...k)); m.matrixWorldNeedsUpdate = true; }); }
  if (sh.key) { key.visible = true; key.position.set(...sh.key.p); key.color.set(sh.key.c); key.intensity = sh.key.i * (0.9 + 0.1 * Math.sin(t * 13) * Math.sin(t * 7.3)); key.distance = sh.key.d || 60; } else key.visible = false;
  fx(sh, t, f); fin.uniforms.fade.value = Math.min(ease(t / (sh.fi ?? 0.001) + (sh.fi ? 0 : 1)), sh.fo ? ease((sh.dur - t) / sh.fo) : 1); draw();
  txt.innerHTML = '<div class=bar style="top:0"></div><div class=bar style="bottom:0"></div>' + (sh.text || []).map((x) => { const a = Math.min(ease((t - x.a) / (x.i || 0.5)), ease((x.b - t) / (x.o || 0.4))); return a <= 0 ? '' : `<div class=${x.k} style="opacity:${a * (x.k === 'fine' ? .8 : 1)};transform:scale(${1 + (t - x.a) * 0.008});letter-spacing:${x.k === 'title' ? (t - x.a) * 0.012 + 'em' : ''}">${x.s}</div>`; }).join(''); return true; };
window.film = film; window.hAt = hAt; window.ready = 1;
