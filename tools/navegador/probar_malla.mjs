import fs from 'node:fs'; import { init, NavMeshQuery } from 'recast-navigation'; import { generateTiledNavMesh } from 'recast-navigation/generators';
await init(); const f = (n, C) => { const b = fs.readFileSync(n); return new C(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); };
const P = f('m.pos', Float32Array), I = f('m.idx', Uint32Array), W = JSON.parse(fs.readFileSync('m.wat')); const N = P.length / 3;
// juego (x norte, y oeste, z arriba) -> Recast (x, z, -y)
const pos = new Float32Array((N + W.length * 4) * 3); for (let k = 0; k < N; k++) { pos[k * 3] = P[k * 3]; pos[k * 3 + 1] = P[k * 3 + 2]; pos[k * 3 + 2] = -P[k * 3 + 1]; }
const idx = new Uint32Array(I.length + W.length * 6); idx.set(I); const S = 533.33333 / 128; let v = N, j = I.length;
for (const [x, y, z] of W) { const q = [[x, y], [x - S, y], [x - S, y - S], [x, y - S]]; q.forEach(([a, b], e) => { pos[(v + e) * 3] = a; pos[(v + e) * 3 + 1] = z; pos[(v + e) * 3 + 2] = -b; }); idx.set([v + 2, v + 1, v, v + 3, v + 2, v], j); v += 4; j += 6; }
const c = [(32 - 49.5) * 533.333, (32 - 36.5) * 533.333], h = Number(process.argv[2] || 266.67), cs = Number(process.argv[3] || 0.6);
const T = Date.now(); const r = generateTiledNavMesh(pos, idx, { cs, ch: 0.25, tileSize: 128, walkableSlopeAngle: 50, walkableHeight: 8, walkableClimb: 5, walkableRadius: 1, maxEdgeLen: 60, maxSimplificationError: 1.5, minRegionArea: 60, mergeRegionArea: 200, maxVertsPerPoly: 6, bounds: [[c[0] - h, -200, -c[1] - h], [c[0] + h, 500, -c[1] + h]] });
if (!r.success) { console.log('fallo', r.error); process.exit(1); } let polys = 0, verts = 0; for (let t = 0; t < r.navMesh.getMaxTiles(); t++) { const hd = r.navMesh.getTile(t).header(); if (hd) { polys += hd.polyCount(); verts += hd.vertCount(); } }
console.log('malla en', Date.now() - T, 'ms; poligonos', polys, 'vertices', verts);
const q = new NavMeshQuery(r.navMesh, { maxNodes: 60000 }); let ok = 0, tot = 0, sum = 0; const ex = [];
const rnd = (s => () => (s = (s * 16807) % 2147483647) / 2147483647)(7);
for (let k = 0; k < 60; k++) { const mk = () => ({ x: c[0] + (rnd() * 2 - 1) * h * .9, y: 80, z: -c[1] + (rnd() * 2 - 1) * h * .9 }); const a = mk(), b = mk(); const p = q.computePath(a, b, { halfExtents: { x: 6, y: 300, z: 6 }, maxPathPolys: 8000, maxStraightPathPoints: 8000 }); tot++; if (!p.success || p.path.length < 2) continue; const e = p.path.at(-1), left = Math.hypot(e.x - b.x, e.z - b.z); let L = 0; for (let s = 1; s < p.path.length; s++) L += Math.hypot(p.path[s].x - p.path[s - 1].x, p.path[s].z - p.path[s - 1].z); if (left < 10) { ok++; const d = Math.hypot(a.x - b.x, a.z - b.z); if (d > 60) { sum += L / d; ex.push((L / d).toFixed(2)); } } }
console.log('rutas completas', ok, '/', tot, 'rodeo:', ex.join(' '));
