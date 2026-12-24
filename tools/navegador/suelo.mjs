// Por casilla: máscara de caminos (1024×1024 bits) y a qué lugar pertenece cada trozo. Salida: suelo/<mapa>_<x>_<y>.bin (deflate).
//   node suelo.mjs <texturas.csv> <AreaTable.jsonl> <resto> <divisor>   (texturas: filas «id;tileset/…» de wowdev/wow-listfile)
import fs from 'node:fs';
import zlib from 'node:zlib';
import * as G from './geometria.mjs';
import { openStore } from './almacen.mjs';
import { isRoad } from './caminos.mjs';

const MAPS = { 0: 775971, 1: 782779, 2991: 7198644, 2995: 7245741 }, N = 1024;
const names = new Map(fs.readFileSync(process.argv[2], 'utf8').split(/\r?\n/).map((l) => { const [id, n] = l.split(';'); return [Number(id), (n || '').replace('tileset/', '').replace(/(_s)?\.blp$/, '')]; }));
const parent = new Map(fs.readFileSync(process.argv[3], 'utf8').split('\n').filter(Boolean).map((l) => { const r = JSON.parse(l); return [r.ID, r.ParentAreaID]; }));
const zoneOf = (a) => { while (parent.get(a)) a = parent.get(a); return a; }, [rest_, div] = process.argv.slice(4).map(Number);
const { read } = openStore(await G.open()), find = (l, t) => l.find((x) => x[0] === t)?.[1];
fs.mkdirSync('suelo', { recursive: true });
const alpha = new Float32Array(4096), report = {};
function layer(d, o, packed, small) {
  if (packed) { let n = 0, p = o; while (n < 4096) { const c = d[p++], k = c & 127; for (let i = 0; i < k && n < 4096; i++) alpha[n++] = d[c & 128 ? p : p + i] / 255; p += c & 128 ? 1 : k; } } else if (small) for (let n = 0; n < 4096; n++) alpha[n] = ((d[o + (n >> 1)] >> (n & 1 ? 4 : 0)) & 15) / 15;
  else for (let n = 0; n < 4096; n++) alpha[n] = (d[o + n] || 0) / 255;
}
for (const [map, wdt] of Object.entries(MAPS)) {
  const l = G.chunks(await read(wdt)), maid = find(l, 'MAID'), big = (find(l, 'MPHD').readUInt32LE(0) & 0x84) !== 0; let done = 0;
  for (let t = 0; t < 4096; t++) {
    const root = maid.readUInt32LE(t * 32), tex = maid.readUInt32LE(t * 32 + 12); if (!root || !tex || (t % 64) % div !== rest_) continue;
    const x = t % 64, y = t >> 6, b = G.chunks(await read(tex, false)), ids = find(b, 'MDID'), sum = new Float32Array(N * N), zones = G.chunks(await read(root)).filter((q) => q[0] === 'MCNK').map((q) => q[1].readUInt32LE(0x34)), use = report[`${map}_${x}_${y}`] = {};
    let c = 0;
    for (const [tag, d] of b) if (tag === 'MCNK') {
      const s = G.chunks(d), ly = find(s, 'MCLY'), al = find(s, 'MCAL'), rest = new Float32Array(4096).fill(1), oy = (c >> 4) * 64, ox = (c & 15) * 64, zone = zoneOf(zones[c]), road_ = (n) => isRoad(n, zone); c++;
      const add = (id, a) => { const n = names.get(id) || String(id), road = road_(n); let total = 0; for (let k = 0; k < 4096; k++) { total += a[k]; if (road) sum[(oy + (k >> 6)) * N + ox + (k & 63)] += a[k]; } use[n] = (use[n] || 0) + total; };
      for (let k = 1; ly && k < ly.length / 16; k++) { const f = ly.readUInt32LE(k * 16 + 4); layer(al, ly.readUInt32LE(k * 16 + 8), f & 0x200, !big); for (let q = 0; q < 4096; q++) rest[q] -= alpha[q]; add(ids.readUInt32LE(ly.readUInt32LE(k * 16) * 4), alpha); }
      if (ly?.length) add(ids.readUInt32LE(ly.readUInt32LE(0) * 4), rest.map((v) => Math.max(0, v)));
    }
    // Media de 7×7: junta el empedrado, que alterna con la tierra de debajo.
    const S = new Float64Array((N + 1) * (N + 1)), out = Buffer.alloc(N * N / 8 + 512), R = 3;
    for (let r = 0; r < N; r++) { let a = 0; for (let q = 0; q < N; q++) { a += Math.min(1, sum[r * N + q]); S[(r + 1) * (N + 1) + q + 1] = S[r * (N + 1) + q + 1] + a; } }
    for (let r = 0; r < N; r++) for (let q = 0; q < N; q++) { const r0 = Math.max(0, r - R), r1 = Math.min(N, r + R + 1), q0 = Math.max(0, q - R), q1 = Math.min(N, q + R + 1); if ((S[r1 * (N + 1) + q1] - S[r0 * (N + 1) + q1] - S[r1 * (N + 1) + q0] + S[r0 * (N + 1) + q0]) / ((r1 - r0) * (q1 - q0)) > 0.27) out[(r * N + q) >> 3] |= 1 << ((r * N + q) & 7); }
    zones.forEach((a, k) => out.writeUInt16LE(a & 0xffff, N * N / 8 + 2 * k));
    fs.writeFileSync(`suelo/${map}_${x}_${y}.bin`, zlib.deflateRawSync(out, { level: 6 })); done++;
  }
  console.log('mapa', map, 'casillas', done);
}
fs.writeFileSync(`suelo-texturas-${rest_}.json`, JSON.stringify(report)); process.exit(0);
