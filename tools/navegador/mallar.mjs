// Calcula la malla transitable de cada casilla y la guarda en malla/<mapa>_<x>_<y>.json. Se puede cortar y relanzar.
//   node mallar.mjs <mapa> <resto> <divisor>   (reparte las casillas entre varios procesos)
// Antes hay que tener suelo/ (suelo.mjs) y puentes.csv: los modelos con «bridge» en el nombre (wowdev/wow-listfile).
import fs from 'node:fs';
import os from 'node:os';
import { init, freeHeightfield, freeCompactHeightfield, freeContourSet, freePolyMesh, freePolyMeshDetail } from 'recast-navigation';
import zlib from 'node:zlib';
// Copia de generators/dist/index.mjs con «globalThis.__mark?.(compactHeightfield, tileConfig, expandedTileBoundsMin);» tras erodeWalkableArea.
import { generateTiledNavMesh } from './node_modules/@recast-navigation/generators/dist/marca.mjs';
import * as G from './geometria.mjs';

const [map, rest, div] = process.argv.slice(2).map(Number);
const only = process.argv[5];
try { os.setPriority(os.constants.priority.PRIORITY_LOW); } catch { /* sin permiso: prioridad normal */ }
await init();
const CELLS = 768, CS = G.TILE / CELLS, CH = 0.25, SUB = 256, MARGIN = 8, S = G.TILE / 128;
const ROAD = 5, WATER = 6, HOT = 7, AREA = { [ROAD]: 4, [WATER]: 1, [HOT]: 2 }, WADE = 1.3;
const bridges = new Set(fs.readFileSync('puentes.csv', 'utf8').split('\n').map((l) => parseInt(l, 10)).filter(Boolean));
const floor = new Map();
function ground(key) { if (!floor.has(key)) { const f = `suelo/${map}_${key.replace(',', '_')}.bin`; floor.set(key, fs.existsSync(f) ? zlib.inflateRawSync(fs.readFileSync(f)) : null); if (floor.size > 30) floor.delete(floor.keys().next().value); } return floor.get(key); }
const LAVA = new Set([3, 4, 7, 8, 11, 12, 15, 19, 20, 21]);
const tiles = new Map(JSON.parse(fs.readFileSync(`mapa-${map}.json`, 'utf8')));
const read = async (id) => (fs.existsSync(`raw/${id}`) ? fs.readFileSync(`raw/${id}`) : null);
const cache = new Map();
async function load(key) {
  if (cache.has(key)) return cache.get(key);
  const e = tiles.get(key); if (!e) return null;
  const mesh = new G.Mesh(), water = [], ids = [], root = await read(e.root), obj = await read(e.obj);
  if (root) G.terrain(root, mesh, water);
  const ground = mesh.i.length;
  if (obj) await G.objects(read, obj, mesh, new Set(), [], ids);
  const out = { p: new Float32Array(mesh.p), i: new Uint32Array(mesh.i), water, ground, ids };
  cache.set(key, out); if (cache.size > 24) cache.delete(cache.keys().next().value);
  return out;
}
async function bake(tx, ty) {
  const xMax = (32 - ty) * G.TILE, xMin = xMax - G.TILE, yMax = (32 - tx) * G.TILE, yMin = yMax - G.TILE;
  const pos = [], idx = [], water = [], seen = new Set(); let lo = 1e9, hi = -1e9;
  // Tablero de los puentes: cuenta como camino aunque debajo haya otro suelo.
  const planks = new Map(), ck = (x, y) => Math.floor(x / CS) * 1048576 + Math.floor(y / CS);
  const deck = (p, i, a, b) => { for (let k = a; k < b; k += 3) { const [A, B, C] = [i[k] * 3, i[k + 1] * 3, i[k + 2] * 3], ux = p[B] - p[A], uy = p[B + 1] - p[A + 1], uz = p[B + 2] - p[A + 2], vx = p[C] - p[A], vy = p[C + 1] - p[A + 1], vz = p[C + 2] - p[A + 2], nz = ux * vy - uy * vx;
    if (Math.abs(nz) < 0.7 * Math.hypot(uy * vz - uz * vy, uz * vx - ux * vz, nz) || !nz) continue; const n = Math.ceil(Math.max(Math.hypot(ux, uy), Math.hypot(vx, vy)) / CS * 1.5) + 1;
    for (let s = 0; s <= n; s++) for (let t = 0; t <= n - s; t++) { const q = ck(p[A] + (ux * s + vx * t) / n, p[A + 1] + (uy * s + vy * t) / n), z = p[A + 2] + (uz * s + vz * t) / n; const l = planks.get(q); if (!l) planks.set(q, [z]); else if (!l.some((h) => Math.abs(h - z) < 1)) l.push(z); } } };
  const inside = (ax, ay, bx, by) => bx >= xMin - MARGIN && ax <= xMax + MARGIN && by >= yMin - MARGIN && ay <= yMax + MARGIN;
  for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) {
    const g = await load(`${tx + dx},${ty + dy}`); if (!g) continue;
    const p = g.p, used = new Map();
    const add = (v) => { let n = used.get(v); if (n === undefined) { n = pos.length / 3; used.set(v, n); const z = p[v * 3 + 2]; pos.push(p[v * 3], z, -p[v * 3 + 1]); if (z < lo) lo = z; if (z > hi) hi = z; } return n; };
    const take = (a, b) => { for (let k = a; k < b; k += 3) { const [q, r, s] = [g.i[k] * 3, g.i[k + 1] * 3, g.i[k + 2] * 3]; if (inside(Math.min(p[q], p[r], p[s]), Math.min(p[q + 1], p[r + 1], p[s + 1]), Math.max(p[q], p[r], p[s]), Math.max(p[q + 1], p[r + 1], p[s + 1]))) idx.push(add(g.i[k]), add(g.i[k + 1]), add(g.i[k + 2])); } };
    take(0, g.ground);
    // Un edificio grande figura en todas las casillas que toca: se cuenta una sola vez.
    for (const [id, a, b, model] of g.ids) if (!seen.has(id)) { seen.add(id); take(a, b); if (bridges.has(model)) deck(p, g.i, a, b); }
    for (const w of g.water) if (inside(w[0] - S, w[1] - S, w[0], w[1])) water.push(w);
  }
  const level = new Map(), bed = new Map();
  for (let k = 0; k < pos.length; k += 3) { const a = pos[k] / S, b = -pos[k + 2] / S, x = Math.round(a), y = Math.round(b); if (Math.abs(a - x) < 0.002 && Math.abs(b - y) < 0.002) { const q = `${x},${y}`, h = bed.get(q); if (h === undefined || pos[k + 1] < h) bed.set(q, pos[k + 1]); } }
  for (const [x, y, z, type, deep] of water) {
    level.set(`${Math.round(x / S)},${Math.round(y / S)}`, [z, LAVA.has(type) ? 2 : 1]);
    if (deep) continue;
    const v = pos.length / 3; pos.push(x, z, -y, x - S, z, -y, x - S, z, -(y - S), x, z, -(y - S)); idx.push(v, v + 1, v + 2, v, v + 2, v + 3);
    if (z < lo) lo = z; if (z > hi) hi = z;
  }
  if (!idx.length) return { subs: [] };
  const base = Math.floor(lo) - 5;
  // Área de cada celda: camino, agua donde ya no se hace pie, lava. Lo que queda sumergido se descarta.
  globalThis.__mark = (c, cfg, low) => { const w = c.width(), h = c.height(), T = G.TILE;
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const x = low[0] + (i + 0.5) * CS, y = -(low[2] + (j + 0.5) * CS), a = x / S, b = y / S, wet = level.get(`${Math.ceil(a)},${Math.ceil(b)}`);
      const tx = 32 - y / T, ty = 32 - x / T, g = ground(`${Math.floor(tx)},${Math.floor(ty)}`), bit = g && Math.floor((ty % 1) * 1024) * 1024 + Math.floor((tx % 1) * 1024), road = g && (g[bit >> 3] >> (bit & 7)) & 1, over = planks.size && planks.get(ck(x, y));
      if (!wet && !road && !over) continue; let deep = true;
      if (wet) { const x0 = Math.floor(a), y0 = Math.floor(b), u = a - x0, v = b - y0, q = (p, o) => bed.get(`${p},${o}`) ?? -1e4; deep = wet[0] - (q(x0, y0) * (1 - u) * (1 - v) + q(x0 + 1, y0) * u * (1 - v) + q(x0, y0 + 1) * (1 - u) * v + q(x0 + 1, y0 + 1) * u * v) > WADE; }
      const s = c.cells(i + j * w), first = s.index(), n = s.count();
      for (let k = first; k < first + n; k++) { if (!c.areas(k)) continue; const z = base + c.spans(k).y() * CH; let to = 0;
        if (over && over.some((d) => Math.abs(d - z) < 1.2)) to = ROAD; else if (wet && z <= wet[0] + 0.8) { if (z < wet[0] - 1.5) { c.raw.set_areas(k, 0); continue; } if (deep) to = wet[1] === 2 ? HOT : WATER; } if (!to && road) to = ROAD;
        if (to) c.raw.set_areas(k, to); } } };
  const r = generateTiledNavMesh(new Float32Array(pos), new Uint32Array(idx), { cs: CS, ch: CH, tileSize: SUB, borderSize: 5, walkableSlopeAngle: 50, walkableHeight: 8, walkableClimb: 5, walkableRadius: 1, maxEdgeLen: 0, maxSimplificationError: 1.8, minRegionArea: 80, mergeRegionArea: 400, maxVertsPerPoly: 6, detailSampleDist: 200, bounds: [[xMin, base, -yMax], [xMax, Math.ceil(hi) + 10, -yMin]] }, true);
  const subs = [];
  if (r.success) for (const t of r.intermediates.tileIntermediates) {
    const m = t.polyMesh; if (!m) continue;
    const nv = m.nverts(), np = m.npolys(), nvp = m.nvp(), V = [], P = [];
    for (let k = 0; k < nv * 3; k++) V.push(m.verts(k));
    for (let k = 0; k < np; k++) {
      const vs = [], ns = [];
      for (let e = 0; e < nvp; e++) { const v = m.polys(k * nvp * 2 + e); if (v === 0xffff) break; vs.push(v); ns.push(m.polys(k * nvp * 2 + nvp + e)); }
      P.push([AREA[m.areas(k)] || 0, vs, ns]);
    }
    subs.push({ x: t.x, y: t.y, V, P });
    if (t.heightfield) freeHeightfield(t.heightfield);
    if (t.compactHeightfield) freeCompactHeightfield(t.compactHeightfield);
    if (t.contourSet) freeContourSet(t.contourSet);
    freePolyMesh(m); if (t.polyMeshDetail) freePolyMeshDetail(t.polyMeshDetail);
  }
  r.intermediates.chunkyTriMesh?.destroy(); r.intermediates.buildContext?.destroy(); r.navMesh?.destroy();
  return { error: r.error, xMin, yMax, base, cs: CS, ch: CH, sub: SUB, subs };
}
fs.mkdirSync('malla', { recursive: true });
const list = [...tiles.keys()].map((k) => k.split(',').map(Number)).sort((a, b) => a[1] - b[1] || a[0] - b[0]);
const rows = [...new Set(list.map((q) => q[1]))], T = Date.now(); let n = 0;
for (const [x, y] of list) {
  if (only ? only !== `${x},${y}` : rows.indexOf(y) % div !== rest) continue;
  const file = `malla/${map}_${x}_${y}.json`; if (!only && fs.existsSync(file)) continue;
  try { const r = await bake(x, y); fs.writeFileSync(file, JSON.stringify(r)); n++; if (r.error) console.log('error', x, y, r.error); if (only || n % 10 === 0) console.log(map, rest, n, `${x},${y}`, r.subs.reduce((s, q) => s + q.P.length, 0), 'poligonos', Math.round((Date.now() - T) / 1000) + ' s'); } catch (e) { console.log('fallo', x, y, e.message); if (/memory|unreachable|bounds/i.test(e.message)) process.exit(3); }
}
console.log(map, rest, 'FIN', n); process.exit(0);
