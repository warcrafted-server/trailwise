// Red gruesa: pasos entre sectores vecinos y distancia andando entre los pasos de un mismo sector, con dos costes: atajando
// (d) y prefiriendo los caminos (e: fuera de ellos todo cuesta ROUGH veces más).
import { CS } from './grafo.mjs';
export const SWIM = 2.5, LAVA = 50, SPAN = 64, JOIN = 8, ROUGH = 2.5;
const cost = (p, off) => (p.a === 1 ? Math.max(SWIM, off) : p.a === 2 ? LAVA : p.a === 4 ? 1 : off);
const mid = (p, e) => { const a = p.v[e], b = p.v[(e + 1) % p.v.length]; return [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]; };
// Zona: polígonos de un sector comunicados sin salir de él.
export function regions(polys, keep) {
  const reg = new Int32Array(polys.length).fill(-1), list = [];
  for (let i = 0; i < polys.length; i++) { if (reg[i] >= 0 || !keep(i)) continue; const id = list.length, s = polys[i].s, m = [i]; reg[i] = id; for (let k = 0; k < m.length; k++) for (const q of polys[m[k]].n) for (const o of q) if (reg[o] < 0 && polys[o].s === s) { reg[o] = id; m.push(o); } list.push({ s, polys: m, gates: [] }); }
  return { reg, list };
}
// Paso: tramo de frontera entre dos zonas; los largos se parten para que el punto medio no obligue a rodeos.
export function gates(polys, reg, list) {
  const pairs = new Map(), out = [];
  polys.forEach((p, i) => { if (reg[i] < 0) return; p.n.forEach((q, e) => q.forEach((o) => { if (polys[o].s === p.s || reg[i] > reg[o]) return; const k = reg[i] * 4194304 + reg[o]; let l = pairs.get(k); if (!l) pairs.set(k, l = []); const w = mid(p, e), x = mid(polys[o], polys[o].n.findIndex((r) => r.includes(i))); const sp = (g, f) => { const a = g.v[f], b = g.v[(f + 1) % g.v.length]; return Math.hypot(a[0] - b[0], a[1] - b[1]); }; l.push({ i, o, w: sp(p, e) <= sp(polys[o], polys[o].n.findIndex((r) => r.includes(i))) ? w : x }); })); });
  for (const l of pairs.values()) { const xs = l.map((q) => q.w[0]), zs = l.map((q) => q.w[1]), ax = Math.max(...xs) - Math.min(...xs) > Math.max(...zs) - Math.min(...zs) ? 0 : 1; l.sort((a, b) => a.w[ax] - b.w[ax]);
    let run = []; const close = () => { if (!run.length) return; const c = (run[0].w[ax] + run.at(-1).w[ax]) / 2; const g = run.reduce((b, q) => (Math.abs(q.w[ax] - c) < Math.abs(b.w[ax] - c) ? q : b)); const id = out.length; out.push(g); list[reg[g.i]].gates.push(id); list[reg[g.o]].gates.push(id); run = []; };
    for (const q of l) { if (run.length && q.w[ax] - run[0].w[ax] > SPAN) close(); run.push(q); } close(); }
  return out;
}
// Distancia desde un paso a todos los polígonos de su zona, por los puntos medios de las aristas. W: lo que se nada en ella.
export function spread(polys, reg, r, from, at, off = 1) {
  const G = new Map([[from, 0]]), W = new Map([[from, 0]]), X = new Map([[from, at]]), done = new Set(), H = [[0, from]];
  while (H.length) { let b = 0; const [g, i] = H[0]; const l = H.pop(); if (H.length) { let k = 0; for (;;) { let c = 2 * k + 1; if (c >= H.length) break; if (c + 1 < H.length && H[c + 1][0] < H[c][0]) c++; if (H[c][0] >= l[0]) break; H[k] = H[c]; k = c; } H[k] = l; }
    if (done.has(i)) continue; done.add(i); const p = polys[i], x = X.get(i), c = cost(p, off); for (let e = 0; e < p.v.length; e++) for (const o of p.n[e]) { if (reg[o] !== r || done.has(o)) continue; const a = p.v[e], q = p.v[(e + 1) % p.v.length], dx = q[0] - a[0], dz = q[1] - a[1], t = Math.max(0.05, Math.min(0.95, ((x[0] - a[0]) * dx + (x[1] - a[1]) * dz) / (dx * dx + dz * dz || 1))); const w = [a[0] + dx * t, a[1] + dz * t], n = g + Math.hypot(w[0] - x[0], w[1] - x[1]) * c; if (n < (G.get(o) ?? 1e18)) { G.set(o, n); X.set(o, w); W.set(o, W.get(i) + (p.a === 1 ? Math.hypot(w[0] - x[0], w[1] - x[1]) : 0)); let k = H.length; H.push([n, o]); while (k) { const u = (k - 1) >> 1; if (H[u][0] <= n) break; H[k] = H[u]; k = u; } H[k] = [n, o]; } } }
  return { G, X, W };
}
export function network(polys, keep) {
  const { reg, list } = regions(polys, keep), G = gates(polys, reg, list); let edges = 0, all = 0;
  list.forEach((z, r) => { const n = z.gates.length; z.d = z.gates.map(() => new Array(n).fill(Infinity));
    z.e = z.d.map((l) => l.slice()); z.w = z.d.map((l) => l.map(() => 0));
    for (const [m, off] of [[z.d, 1], [z.e, ROUGH]]) z.gates.forEach((g, a) => { const here = reg[G[g].i] === r ? G[g].i : G[g].o, f = spread(polys, reg, r, here, G[g].w, off); z.gates.forEach((h, b) => { if (a === b) return; const p = reg[G[h].i] === r ? G[h].i : G[h].o, x = f.X.get(p); if (!x) return; const d = (f.G.get(p) + Math.hypot(x[0] - G[h].w[0], x[1] - G[h].w[1]) * cost(polys[p], off)) * CS; if (m === z.d && d < m[a][b]) z.w[a][b] = z.w[b][a] = (f.W.get(p) + (polys[p].a === 1 ? Math.hypot(x[0] - G[h].w[0], x[1] - G[h].w[1]) : 0)) * CS; m[a][b] = Math.min(m[a][b], d); m[b][a] = Math.min(m[b][a], d); }); });
    // Se quita el enlace directo que equivale a pasar por un paso intermedio.
    z.k = z.d.map((row) => row.map((d) => d < Infinity)); for (let a = 0; a < n; a++) for (let b = a + 1; b < n; b++) { all++; const via = (m, c) => m[a][c] < m[a][b] && m[c][b] < m[a][b] && m[a][c] + m[c][b] <= m[a][b] * 1.02;
      for (let c = 0; c < n; c++) if (c !== a && c !== b && via(z.d, c) && via(z.e, c)) { z.k[a][b] = z.k[b][a] = false; break; } if (z.k[a][b]) edges++; } });
  return { reg, list, gates: G, edges, all };
}
// Bajadas en la red: enlaces de un solo sentido entre los pasos de la zona de arriba y los de abajo, solo si mejoran lo que
// ya se puede andar. drops: salida de caidas.mjs.
export function falls(polys, net, drops, gain = 25) {
  const { reg, list, gates: G } = net, best = new Map(), near = new Map();
  for (const z of list) z.gates.forEach((g, a) => z.gates.forEach((h, b) => { if (a !== b && z.k[a][b]) { if (!near.has(g)) near.set(g, []); near.get(g).push([h, z.d[a][b]]); } }));
  const ends = (i, at, off) => { const r = reg[i], f = spread(polys, reg, r, i, at, off); return list[r].gates.map((g) => { const p = reg[G[g].i] === r ? G[g].i : G[g].o, x = f.X.get(p); return x ? [g, (f.G.get(p) + Math.hypot(x[0] - G[g].w[0], x[1] - G[g].w[1]) * cost(polys[p], off)) * CS] : null; }).filter(Boolean); };
  for (const [a, b, ax, az, bx, bz] of drops) { if (reg[a] < 0 || reg[b] < 0) continue; const own = Math.hypot(ax - bx, az - bz) * CS + 2, [u, v, U, V] = [ends(a, [ax, az], 1), ends(b, [bx, bz], 1), ends(a, [ax, az], ROUGH), ends(b, [bx, bz], ROUGH)];
    u.forEach(([g, d], i) => v.forEach(([h, e], j) => { if (g === h) return; const k = g * 1048576 + h, n = d + own + e, was = best.get(k); if (!was || n < was[2]) best.set(k, [g, h, n, U[i][1] + own + V[j][1]]); })); }
  // Se descarta lo que ya se consigue andando con poco más.
  const by = new Map(); for (const q of best.values()) { if (!by.has(q[0])) by.set(q[0], []); by.get(q[0]).push(q); }
  const out = []; for (const [g, l] of by) { const limit = Math.max(...l.map((q) => q[2])) + gain, D = new Map([[g, 0]]), H = [[0, g]], done = new Set(); while (H.length) { let b = 0; for (let k = 1; k < H.length; k++) if (H[k][0] < H[b][0]) b = k; const [d, i] = H[b]; H[b] = H.at(-1); H.pop(); if (done.has(i)) continue; done.add(i); for (const [o, n] of near.get(i) || []) { const t = d + n; if (t < limit && t < (D.get(o) ?? 1e9)) { D.set(o, t); H.push([t, o]); } } }
    const good = l.filter((q) => q[2] + gain < (D.get(q[1]) ?? 1e9)).sort((a, b) => a[2] - b[2]), kept = [];
    for (const q of good) if (!kept.some((r) => (near.get(r[1]) || []).some(([o, n]) => o === q[1] && r[2] + n <= q[2] * 1.03 + 3))) kept.push(q); out.push(...kept); }
  return out.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
}
