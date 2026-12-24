// Escribe los datos que carga el juego: red gruesa y detalle por casilla. Uso: node empaquetar.mjs <mapa> <archivo.lua> <AreaTable.jsonl>
// Todo va por columnas de bytes (comprime mejor), en deflate y base64. El formato lo lee Core/Data.lua.
import fs from 'node:fs'; import zlib from 'node:zlib'; import * as N from './grafo.mjs'; import * as R from './red.mjs';
// Antes, caidas.mjs: las bajadas de caidas/<mapa>_*.json.
const map = Number(process.argv[2]), out = process.argv[3], MIN = 1500;
const u16 = (l) => { const n = l.length, b = Buffer.alloc(n * 2); l.forEach((v, i) => { const w = v & 0xffff; b[i] = w & 255; b[n + i] = w >> 8; }); return b; };
const u8 = (l) => Buffer.from(l), delta = (l) => { let p = 0; return l.map((v) => { const d = v - p; p = v; return d; }); };
const pack = (l) => zlib.deflateRawSync(Buffer.concat(l), { level: 9 }).toString('base64');
const { polys } = N.load(map), { c, size } = N.components(polys), keep = (i) => size[c[i]][1] >= MIN;
const net = R.network(polys, keep), local = new Int32Array(polys.length).fill(-1), subs = new Map();
polys.forEach((p, i) => { if (!keep(i)) return; let s = subs.get(p.s); if (!s) subs.set(p.s, s = []); local[i] = s.length; s.push(i); });
const drops = fs.readdirSync('caidas').filter((f) => f.startsWith(map + '_')).flatMap((f) => JSON.parse(fs.readFileSync('caidas/' + f))).filter((q) => keep(q[0]) && keep(q[1])), down = new Map();
for (const q of drops) { if (!down.has(q[0])) down.set(q[0], []); down.get(q[0]).push(q); }
const tiles = new Map();
for (const [s, ids] of [...subs].sort((a, b) => a[0] - b[0])) {
  const sx = Math.floor(s / 65536), sz = s % 65536, V = new Map(), xs = [], zs = [], hs = [], head = [], idx = [], jump = [];
  let low = Infinity; for (const i of ids) for (const v of polys[i].v) low = Math.min(low, v[2]); low = Math.floor(low);
  for (const i of ids) { const p = polys[i]; head.push(p.v.length * 16 + p.a); for (const v of p.v) { const k = v.join(); let n = V.get(k); if (n === undefined) { V.set(k, n = xs.length); xs.push(v[0] - sx * 256); zs.push(v[1] - sz * 256); hs.push(Math.round((v[2] - low) * 4)); } idx.push(n); } }
  // Pasos que no se deducen de las aristas compartidas: rendijas cerradas, dentro del sector o hacia el vecino.
  ids.forEach((i, me) => { const p = polys[i]; p.n.forEach((q, e) => q.forEach((o) => { if (local[o] < 0) return; const t = polys[o]; if (t.s === p.s) { const a = p.v[e].join(), b = p.v[(e + 1) % p.v.length].join(); if (t.v.some((v, k) => v.join() === b && t.v[(k + 1) % t.v.length].join() === a)) return; } jump.push([me, e, t.s === p.s ? 4 : 0, local[o], t.s]); })); });
  const side = (t) => { const dx = Math.floor(t / 65536) - sx, dz = (t % 65536) - sz; return (dx + 1) * 3 + dz + 1; };
  const J = jump.map((j) => [j[0], j[1] * 16 + side(j[4]), j[3]]);
  const F = ids.flatMap((i, me) => (down.get(i) || []).map((q) => [me, side(polys[q[1]].s), local[q[1]], (q[2] - sx * 256) * 8, (q[3] - sz * 256) * 8, (q[4] - sx * 256 + 256) * 8, (q[5] - sz * 256 + 256) * 8, Math.min(255, q[6] * 10)].map(Math.round))), fc = (k) => F.map((f) => f[k]);
  const T = Math.floor(sx / 3) * 64 + Math.floor(sz / 3); if (!tiles.has(T)) tiles.set(T, []);
  tiles.get(T).push([u8([(sx % 3) * 3 + (sz % 3)]), u16([xs.length, ids.length, idx.length, J.length, low, F.length]), u16(delta(xs)), u16(delta(zs)), u16(delta(hs)), u8(head), u16(delta(idx)), u16(delta(J.map((j) => j[0]))), u8(J.map((j) => j[1])), u16(delta(J.map((j) => j[2]))), ...(F.length ? [u16(delta(fc(0))), u8(fc(1)), u16(fc(2)), u16(fc(3)), u16(fc(4)), u16(fc(5)), u16(fc(6)), u8(fc(7))] : [])]);
}
const G = net.gates, E = []; net.list.forEach((z) => { for (let a = 0; a < z.gates.length; a++) for (let b = a + 1; b < z.gates.length; b++) if (z.k[a][b]) E.push([z.gates[a], z.gates[b], Math.min(65535, Math.round(z.d[a][b] * 2)), Math.min(65535, Math.max(0, Math.round((z.e[a][b] - z.d[a][b]) * 2))), Math.min(65535, Math.round(z.w[a][b]))]); }); E.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
const col = (f) => u16(delta(G.map(f))), of = (k, i) => polys[k].s >= 0 && (i ? polys[k].s % 65536 : Math.floor(polys[k].s / 65536));
// Nivel de cada sector: media de sus trozos de 33 yd; el lugar sin nivel toma la mediana de su zona, y 0 es que no se sabe.
const A = new Map(fs.readFileSync(process.argv[4], 'utf8').split('\n').filter(Boolean).map((l) => { const r = JSON.parse(l); return [r.ID, r]; })), zoneOf = (a) => { while (A.get(a)?.ParentAreaID) a = A.get(a).ParentAreaID; return a; };
const known = new Map(); for (const r of A.values()) if (r.ExplorationLevel > 0) { const z = zoneOf(r.ID); if (!known.has(z)) known.set(z, []); known.get(z).push(r.ExplorationLevel); }
const areaLevel = (a) => { if (!a) return 0; const v = A.get(a)?.ExplorationLevel; if (v > 0) return v; const l = known.get(zoneOf(a)); return l ? l.sort((x, y) => x - y)[l.length >> 1] : 0; };
const areas = new Map(), S = [...subs.keys()].sort((a, b) => a - b), level = S.map((s) => {
  const sx = Math.floor(s / 65536), sz = s % 65536, ty = 63 - Math.floor(sx / 3), tx = Math.floor(sz / 3), k = `${tx}_${ty}`; if (!areas.has(k)) { const f = `suelo/${map}_${k}.bin`; areas.set(k, fs.existsSync(f) ? zlib.inflateRawSync(fs.readFileSync(f)).subarray(131072) : null); }
  const d = areas.get(k); if (!d) return 0; let sum = 0, n = 0; const r0 = (2 - sx % 3) * 16 / 3, c0 = (sz % 3) * 16 / 3;
  for (let r = Math.floor(r0); r < r0 + 16 / 3; r++) for (let c = Math.floor(c0); c < c0 + 16 / 3; c++) { if (r > 15 || c > 15) continue; const v = areaLevel(d.readUInt16LE((r * 16 + c) * 2)); if (v) { sum += v; n++; } } return n ? Math.round(sum / n) : 0; });
const L = R.falls(polys, net, drops), half = (v) => Math.min(65535, Math.round(v * 2));
const red = pack([u16([G.length, E.length & 0xffff, E.length >> 16, S.length]), col((g) => Math.round(g.w[0])), col((g) => Math.round(g.w[1])), col((g) => Math.round(g.w[2])), col((g) => of(g.i, 0)), col((g) => of(g.i, 1)), col((g) => local[g.i]), col((g) => of(g.o, 0)), col((g) => of(g.o, 1)), col((g) => local[g.o]), u16(delta(E.map((e) => e[0]))), u16(E.map((e) => e[1] - e[0])), u16(E.map((e) => e[2])), u16(E.map((e) => e[3])), u16(delta(S.map((s) => Math.floor(s / 65536)))), u16(delta(S.map((s) => s % 65536))), u8(level), u16(E.map((e) => e[4])), u16([L.length]), u16(delta(L.map((q) => q[0]))), u16(delta(L.map((q) => q[1]))), u16(L.map((q) => half(q[2]))), u16(L.map((q) => half(q[3])))]);
const lines = [...tiles].sort((a, b) => a[0] - b[0]).map(([k, l]) => `[${k}]="${pack([u8([l.length]), ...l.flat()])}",`);
fs.writeFileSync(out, `-- Generado por tools/navegador/empaquetar.mjs. No editar.\nTrailwise.Register(${map}, "${red}", {\n${lines.join('\n')}\n}, 2)\n`);
console.log('mapa', map, 'casillas', tiles.size, 'pasos', G.length, 'enlaces', E.length, 'bajadas', drops.length, 'en la red', L.length, 'sectores con nivel', level.filter(Boolean).length + '/' + S.length, 'red', (red.length / 1e6).toFixed(2), 'MB; total', (fs.statSync(out).size / 1e6).toFixed(2), 'MB');
