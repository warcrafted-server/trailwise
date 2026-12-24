// Bajadas de un solo sentido: bordes de la malla desde los que se puede caer o resbalar sin daño a otro suelo transitable y
// que ahorran un rodeo. Simula el paso con la geometría sólida del cliente.  node caidas.mjs <mapa> <resto> <divisor> [x,y]
// Escribe caidas/<mapa>_<resto>.json: [polígono de arriba, de abajo, gx, gz, gx, gz, desnivel].
import fs from 'node:fs'; import os from 'node:os'; import * as G from './geometria.mjs'; import * as N from './grafo.mjs';
const [map, rest, div] = process.argv.slice(2).map(Number), only = process.argv[5];
try { os.setPriority(os.constants.priority.PRIORITY_LOW); } catch { /* prioridad normal */ }
const DROP = 12, LOW = 1.2, FAR = 14, STEP = 0.4, SAVE = 40, MIN = 1500, CS = N.CS, CELL = 2;
const { polys } = N.load(map), { c, size } = N.components(polys), keep = (i) => size[c[i]][1] >= MIN;
const tiles = new Map(JSON.parse(fs.readFileSync(`mapa-${map}.json`, 'utf8'))), cache = new Map();
const read = async (id) => (fs.existsSync(`raw/${id}`) ? fs.readFileSync(`raw/${id}`) : null);
async function load(key) { if (cache.has(key)) return cache.get(key); const e = tiles.get(key); if (!e) return null; const mesh = new G.Mesh(), ids = [], root = await read(e.root), obj = await read(e.obj); if (root) G.terrain(root, mesh, []); const ground = mesh.i.length; if (obj) await G.objects(read, obj, mesh, new Set(), [], ids);
  const out = { p: new Float32Array(mesh.p), i: new Uint32Array(mesh.i), ground, ids }; cache.set(key, out); if (cache.size > 9) cache.delete(cache.keys().next().value); return out; }
// Polígonos por cuadros de 16 celdas, para saber dónde se aterriza.
const PC = 16, where = new Map();
polys.forEach((p, i) => { if (!keep(i)) return; const xs = p.v.map((q) => q[0]), zs = p.v.map((q) => q[1]); for (let a = Math.floor(Math.min(...xs) / PC); a <= Math.floor(Math.max(...xs) / PC); a++) for (let b = Math.floor(Math.min(...zs) / PC); b <= Math.floor(Math.max(...zs) / PC); b++) { const k = a * 65536 + b; let l = where.get(k); if (!l) where.set(k, l = []); l.push(i); } });
// Altura del polígono en (x, z) si lo contiene: media de sus vértices según la cercanía.
function floorAt(p, x, z) { for (let e = 0; e < p.v.length; e++) { const a = p.v[e], b = p.v[(e + 1) % p.v.length]; if ((b[0] - a[0]) * (z - a[1]) - (b[1] - a[1]) * (x - a[0]) > 0) return null; } let s = 0, w = 0; for (const v of p.v) { const k = 1 / (0.1 + Math.hypot(v[0] - x, v[1] - z)); s += v[2] * k; w += k; } return s / w; }
function land(x, z, h) { let best = null; for (const i of where.get(Math.floor(x / PC) * 65536 + Math.floor(z / PC)) || []) { if (polys[i].a === 2) continue; const f = floorAt(polys[i], x, z); if (f === null) continue; const d = Math.abs(f - h); if (d < 2.5 && (!best || d < best[1])) best = [i, d]; } return best && best[0]; }
// Coste de volver andando de un polígono a otro, si no pasa del tope.
function walk(from, x, z, to, tx, tz, limit) { const D = new Map([[from, 0]]), X = new Map([[from, [x, z]]]), H = [[0, from]], done = new Set(); while (H.length) { let b = 0; for (let k = 1; k < H.length; k++) if (H[k][0] < H[b][0]) b = k; const [d, i] = H[b]; H[b] = H.at(-1); H.pop(); if (done.has(i)) continue; done.add(i); const at = X.get(i); if (i === to) return d + Math.hypot(at[0] - tx, at[1] - tz) * CS; const p = polys[i]; for (let e = 0; e < p.v.length; e++) for (const o of p.n[e]) { if (done.has(o)) continue; const a = p.v[e], q = p.v[(e + 1) % p.v.length], dx = q[0] - a[0], dz = q[1] - a[1], t = Math.max(0.05, Math.min(0.95, ((at[0] - a[0]) * dx + (at[1] - a[1]) * dz) / (dx * dx + dz * dz || 1))), w = [a[0] + dx * t, a[1] + dz * t], n = d + Math.hypot(w[0] - at[0], w[1] - at[1]) * CS; if (n + Math.hypot(w[0] - tx, w[1] - tz) * CS > limit || n >= (D.get(o) ?? 1e9)) continue; D.set(o, n); X.set(o, w); H.push([n, o]); } } return Infinity; }
// Aristas libres por casilla.
const edges = new Map();
polys.forEach((p, i) => { if (!keep(i) || p.a === 2) return; let mx = 0, mz = 0; for (const v of p.v) { mx += v[0] / p.v.length; mz += v[1] / p.v.length; } p.v.forEach((a, e) => { if (p.n[e].length) return; const b = p.v[(e + 1) % p.v.length], l = Math.hypot(b[0] - a[0], b[1] - a[1]); if (l < 2) return; let nx = (b[1] - a[1]) / l, nz = -(b[0] - a[0]) / l; if ((mx - a[0]) * nx + (mz - a[1]) * nz > 0) { nx = -nx; nz = -nz; }
  const n = Math.max(1, Math.round(l * CS / 4)); for (let k = 0; k < n; k++) { const t = (k + 0.5) / n, x = a[0] + (b[0] - a[0]) * t, z = a[1] + (b[1] - a[1]) * t, key = `${Math.floor(z / N.CELLS)},${63 - Math.floor(x / N.CELLS)}`; if (!edges.has(key)) edges.set(key, []); edges.get(key).push([i, x, z, a[2] + (b[2] - a[2]) * t, nx, nz]); } }); });
const out = [], T = Date.now(); let tried = 0, n = 0;
const list = [...edges.keys()].filter((k) => tiles.has(k)).sort((a, b) => { const [p, q] = [a, b].map((k) => k.split(',').map(Number)); return p[1] - q[1] || p[0] - q[0]; });
const mine = only ? [only] : list.slice(Math.floor(list.length * rest / div), Math.floor(list.length * (rest + 1) / div));
for (const key of mine) {
  const [tx, ty] = key.split(',').map(Number), spots = edges.get(key) || [], near = new Set(), cell = (x, y) => Math.floor(x / CELL) * 1048576 + Math.floor(y / CELL);
  for (const s of spots) { const [x, y] = N.toWorld(s[1], s[2]); for (let a = -FAR; a <= FAR; a += CELL) for (let b = -FAR; b <= FAR; b += CELL) near.add(cell(x + a, y + b)); }
  const grid = new Map(), seen = new Set();
  for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) { const g = await load(`${tx + dx},${ty + dy}`); if (!g) continue; const p = g.p;
    const xm = (32 - ty) * G.TILE, ym = (32 - tx) * G.TILE;
    const take = (a, b) => { for (let k = a; k < b; k += 3) { const A = g.i[k] * 3, B = g.i[k + 1] * 3, C = g.i[k + 2] * 3, x0 = Math.min(p[A], p[B], p[C]), x1 = Math.max(p[A], p[B], p[C]), y0 = Math.min(p[A + 1], p[B + 1], p[C + 1]), y1 = Math.max(p[A + 1], p[B + 1], p[C + 1]); if (x1 < xm - G.TILE - FAR || x0 > xm + FAR || y1 < ym - G.TILE - FAR || y0 > ym + FAR) continue;
      let t = null; for (let i = Math.floor(x0 / CELL); i <= Math.floor(x1 / CELL); i++) for (let j = Math.floor(y0 / CELL); j <= Math.floor(y1 / CELL); j++) { const q = i * 1048576 + j; if (!near.has(q)) continue; t ??= [p[A], p[A + 1], p[A + 2], p[B], p[B + 1], p[B + 2], p[C], p[C + 1], p[C + 2]]; let l = grid.get(q); if (!l) grid.set(q, l = []); l.push(t); } } };
    take(0, g.ground); for (const [id, a, b] of g.ids) if (!seen.has(id)) { seen.add(id); take(a, b); } }
  // Suelos bajo un punto: el más alto que no pase de «top».
  const under = (x, y, top) => { let best = -Infinity; for (const t of grid.get(cell(x, y)) || []) { const d = (t[4] - t[7]) * (t[0] - t[6]) + (t[6] - t[3]) * (t[1] - t[7]); if (Math.abs(d) < 1e-6) continue; const u = ((t[4] - t[7]) * (x - t[6]) + (t[6] - t[3]) * (y - t[7])) / d, v = ((t[7] - t[1]) * (x - t[6]) + (t[0] - t[6]) * (y - t[7])) / d; if (u < -1e-4 || v < -1e-4 || u + v > 1.0001) continue; const z = u * t[2] + v * t[5] + (1 - u - v) * t[8]; if (z <= top && z > best) best = z; } return best; };
  // Pared entre dos puntos a una altura: corte del segmento con cualquier cara.
  const wall = (x0, y0, x1, y1, z) => { const dx = x1 - x0, dy = y1 - y0; for (const q of new Set([cell(x0, y0), cell(x1, y1)])) for (const t of grid.get(q) || []) { const e1 = [t[3] - t[0], t[4] - t[1], t[5] - t[2]], e2 = [t[6] - t[0], t[7] - t[1], t[8] - t[2]], h = [dy * e2[2], -dx * e2[2], dx * e2[1] - dy * e2[0]], a = e1[0] * h[0] + e1[1] * h[1] + e1[2] * h[2]; if (Math.abs(a) < 1e-9) continue; const s = [x0 - t[0], y0 - t[1], z - t[2]], u = (s[0] * h[0] + s[1] * h[1] + s[2] * h[2]) / a; if (u < 0 || u > 1) continue; const r = [s[1] * e1[2] - s[2] * e1[1], s[2] * e1[0] - s[0] * e1[2], s[0] * e1[1] - s[1] * e1[0]], v = (dx * r[0] + dy * r[1]) / a; if (v < 0 || u + v > 1) continue; const w = (e2[0] * r[0] + e2[1] * r[1] + e2[2] * r[2]) / a; if (w >= 0 && w <= 1) return true; } return false; };
  const best = new Map();
  for (const [i, gx, gz, h, nx, nz] of spots) { tried++; let [x, y] = N.toWorld(gx, gz); const ux = nx, uy = -nz; let z = under(x, y, h + 2); if (z < h - 3) continue; const z0 = z; let top = z;
    for (let far = STEP; far <= FAR; far += STEP) { const x1 = x + ux * STEP, y1 = y + uy * STEP; let hit = wall(x, y, x1, y1, z + 0.7) || wall(x, y, x1, y1, z + 1.9); for (const s of [-0.5, 0.5]) hit ||= wall(x - uy * s, y + ux * s, x1 - uy * s, y1 + ux * s, z + 1.2); if (hit) break; const g = under(x1, y1, z + 0.6); if (g < z0 - DROP) break; x = x1; y = y1; z = g; if (g > z0 + 0.7) break; if (z0 - z < LOW) continue;
      const [lx, lz] = N.toGrid(x, y), j = land(lx, lz, z); if (j === null || j === i) continue;
      // El suelo de llegada tiene que ser llano a los lados: no el filo de otra pared.
      if ([-0.7, 0.7].some((s) => Math.abs(under(x - uy * s, y + ux * s, z + 1.5) - z) > 1.2)) continue;
      const k = i * 2097152 * 4 + j, was = best.get(k), d = z0 - z; if (!was || d < was[6]) best.set(k, [i, j, gx, gz, lx, lz, d]); break; } }
  // Una por cada trecho de borde, la de menos desnivel, y solo si volver andando es un rodeo.
  const taken = []; for (const q of [...best.values()].sort((a, b) => a[6] - b[6])) { if (taken.some((t) => c[t[0]] === c[q[0]] && Math.hypot(t[2] - q[2], t[3] - q[3]) * CS < 10 && Math.hypot(t[4] - q[4], t[5] - q[5]) * CS < 14 && Math.abs(polys[t[0]].v[0][2] - polys[q[0]].v[0][2]) < 5)) continue;
    const own = Math.hypot(q[2] - q[4], q[3] - q[5]) * CS; if (walk(q[0], q[2], q[3], q[1], q[4], q[5], own + SAVE) < Infinity) continue; taken.push(q); out.push(q.map((v, k) => (k > 1 ? Math.round(v * 10) / 10 : v))); }
  if (++n % 20 === 0 || only) console.log(map, rest, `${n}/${mine.length}`, key, out.length, 'bajadas de', tried, Math.round((Date.now() - T) / 1000) + ' s');
}
fs.mkdirSync('caidas', { recursive: true }); fs.writeFileSync(`caidas/${map}_${only ? 'x' : rest}.json`, JSON.stringify(out)); console.log(map, rest, 'FIN', out.length, Math.round((Date.now() - T) / 1000) + ' s'); process.exit(0);
