// Une las mallas de todas las casillas de un mapa en un grafo de polígonos con sus vecinos.
import fs from 'node:fs';
export const CELLS = 768, CS = 533.33333 / CELLS, CH = 0.25;
const CLIMB = 1.6;
// Listas justas: un push a una vacía reserva 17 huecos y, con millones de aristas, un mapa no cabe en memoria.
const NONE = Object.freeze([]), add = (p, e, o) => { p.n[e] = p.n[e].length ? [...p.n[e], o] : [o]; };
// Coordenadas globales: gx crece al norte, gz al este (en celdas); altura en yardas.
export const toWorld = (gx, gz) => [(gx / CELLS - 31) * 533.33333 - 533.33333, (32 - gz / CELLS) * 533.33333];
export const toGrid = (x, y) => [(x / 533.33333 + 32) * CELLS, (32 - y / 533.33333) * CELLS];
export function load(map, dir = 'malla') {
  const polys = [], border = new Map(), stats = { error: 0, bajo: 0, tierra: 0, agua: 0, lava: 0 };
  for (const f of fs.readdirSync(dir)) {
    const [m, tx, ty] = f.replace('.json', '').split('_').map(Number); if (m !== map) continue;
    const d = JSON.parse(fs.readFileSync(`${dir}/${f}`)); if (d.error) stats.error++;
    for (const s of d.subs) {
      const ox = (63 - ty) * CELLS + s.x * 256, oz = tx * CELLS + s.y * 256, map2 = [], V = [], at = (q) => (V[q] ??= [ox + s.V[q * 3], oz + s.V[q * 3 + 2], d.base + s.V[q * 3 + 1] * CH]); // vértices compartidos: ahorra mucha memoria
      s.P.forEach(([area, vs], k) => { stats[['tierra', 'agua', 'lava', 'bajo'][area]]++; if (area === 3) { map2[k] = -1; return; } map2[k] = polys.length; polys.push({ a: area, s: (ox / 256) * 65536 + oz / 256, v: vs.map(at), n: vs.map(() => NONE) }); });
      s.P.forEach(([area, vs, ns], k) => { if (area === 3) return; const me = map2[k], p = polys[me];
        ns.forEach((o, e) => { if (o === 0xffff) return; if (!(o & 0x8000)) { if (map2[o] >= 0) add(p, e, map2[o]); return; }
          const side = o & 0xf, a = p.v[e], b = p.v[(e + 1) % p.v.length]; if (side > 3) return; const along = side === 0 || side === 2 ? 1 : 0, line = side === 0 || side === 2 ? 'x' + a[0] : 'z' + a[1];
          if (!border.has(line)) border.set(line, []); const lo = Math.min(a[along], b[along]), hi = Math.max(a[along], b[along]); border.get(line).push({ side, lo, hi, zl: a[along] <= b[along] ? a[2] : b[2], zh: a[along] <= b[along] ? b[2] : a[2], me, e }); }); });
    }
  }
  let links = 0;
  for (const l of border.values()) { const A = l.filter((q) => q.side === 0 || q.side === 3), B = l.filter((q) => q.side === 2 || q.side === 1).sort((a, b) => a.lo - b.lo); A.sort((a, b) => a.lo - b.lo); let s = 0;
    for (const a of A) { while (s < B.length && B[s].hi + 600 < a.lo) s++; for (let k = s; k < B.length && B[k].lo < a.hi; k++) { const b = B[k], lo = Math.max(a.lo, b.lo), hi = Math.min(a.hi, b.hi); if (hi - lo < 1) continue; const z = (q, t) => q.zl + (q.zh - q.zl) * (q.hi === q.lo ? 0 : (t - q.lo) / (q.hi - q.lo)), m = (lo + hi) / 2, off = (t) => Math.abs(z(a, t) - z(b, t));
      // Las aristas largas simplifican la altura por separado a cada lado: se admite algo más de desnivel en el centro.
      if (Math.min(off(lo), off(hi)) > CLIMB && off(m) > Math.min(5, CLIMB + (hi - lo) * CS * 0.1)) continue; add(polys[a.me], a.e, b.me); add(polys[b.me], b.e, a.me); links++; } } }
  const closed = closeGaps(polys);
  return { polys, stats, links, closed };
}
// Vecinos directos o con un solo polígono en medio: ahí la rendija no aporta un paso nuevo.
const near = (polys, i, j) => polys[i].n.some((q) => q.some((k) => k === j || polys[k].n.some((r) => r.includes(j))));
// Une bordes sueltos separados por una rendija menor que la que dejaría una pared (el margen de cada lado ya suma más).
function closeGaps(polys) {
  const cell = 4, h = new Map(), free = [];
  polys.forEach((p, i) => p.v.forEach((a, e) => { if (p.n[e].length) return; const b = p.v[(e + 1) % p.v.length]; const f = { i, e, a, b }; free.push(f); const n = Math.max(1, Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / cell)); for (let k = 0; k <= n; k++) { const key = Math.floor((a[0] + (b[0] - a[0]) * k / n) / cell) * 65536 + Math.floor((a[1] + (b[1] - a[1]) * k / n) / cell); let l = h.get(key); if (!l) h.set(key, l = []); if (l[l.length - 1] !== f) l.push(f); } }));
  let n = 0;
  for (const f of free) for (const v of [f.a, f.b]) { const cx = Math.floor(v[0] / cell), cz = Math.floor(v[1] / cell); for (let x = cx - 1; x <= cx + 1; x++) for (let z = cz - 1; z <= cz + 1; z++) for (const g of h.get(x * 65536 + z) || []) { if (g.i === f.i || near(polys, f.i, g.i)) continue; const dx = g.b[0] - g.a[0], dz = g.b[1] - g.a[1], t = Math.max(0, Math.min(1, ((v[0] - g.a[0]) * dx + (v[1] - g.a[1]) * dz) / (dx * dx + dz * dz || 1))); if (Math.hypot(v[0] - g.a[0] - t * dx, v[1] - g.a[1] - t * dz) * CS > 1.05 || Math.abs(v[2] - g.a[2] - t * (g.b[2] - g.a[2])) > CLIMB) continue; add(polys[f.i], f.e, g.i); add(polys[g.i], g.e, f.i); n++; } }
  return n;
}
export function components(polys) { const c = new Int32Array(polys.length).fill(-1), size = []; for (let i = 0; i < polys.length; i++) { if (c[i] >= 0) continue; const id = size.length, st = [i]; c[i] = id; let area = 0, n = 0; while (st.length) { const k = st.pop(), p = polys[k]; n++; let s = 0; for (let e = 0; e < p.v.length; e++) { const a = p.v[e], b = p.v[(e + 1) % p.v.length]; s += a[0] * b[1] - a[1] * b[0]; } area += Math.abs(s) / 2; for (const ns of p.n) for (const o of ns) if (c[o] < 0) { c[o] = id; st.push(o); } } size.push([n, Math.round(area * CS * CS), i]); } return { c, size }; }
