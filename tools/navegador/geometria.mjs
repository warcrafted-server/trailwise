// Lee del cliente la geometría sólida de un bloque de casillas ADT: relieve, agua, edificios (WMO) y objetos (M2).
import { CASCClient } from '@rhyster/wow-casc-dbc';
import fs from 'node:fs';
export const MID = 17066.66656, TILE = 533.33333, CELL = TILE / 16 / 8;
export async function open() {
  const v = await CASCClient.getProductVersion('eu', 'wowf');
  const c = new CASCClient('eu', 'wowf', v); await c.init(); await c.loadRemoteTACTKeys();
  fs.mkdirSync('raw', { recursive: true });
  const get = async (id) => {
    const f = `raw/${id}`; if (fs.existsSync(f)) return fs.readFileSync(f);
    const k = c.getContentKeysByFileDataID(id); if (!k?.length) return null;
    const r = await c.getFileByContentKey(k[0].cKey, true); const b = r.buffer || r; fs.writeFileSync(f, b); return b; };
  return { get, client: c, version: v.VersionsName };
}
export const chunks = (b, rev = true) => { const o = []; let p = 0; while (p + 8 <= b.length) { let t = b.toString('latin1', p, p + 4); if (rev) t = [...t].reverse().join(''); const n = b.readUInt32LE(p + 4); o.push([t, b.subarray(p + 8, p + 8 + n)]); p += 8 + n; } return o; };
const find = (l, t) => l.find((x) => x[0] === t)?.[1];
export class Mesh { constructor() { this.p = []; this.i = []; } vert(x, y, z) { this.p.push(x, y, z); return this.p.length / 3 - 1; } tri(a, b, c) { this.i.push(a, b, c); } }
export async function tiles(get, wdt) { const m = find(chunks(await get(wdt)), 'MAID'); const o = new Map(); for (let i = 0; i < 4096; i++) { const r = m.readUInt32LE(i * 32); if (r) o.set(`${i % 64},${i >> 6}`, { root: r, obj: m.readUInt32LE(i * 32 + 4) }); } return o; }
export function terrain(b, mesh, water) {
  const list = chunks(b); let n = 0;
  for (const [tag, d] of list) if (tag === 'MCNK') {
    const flags = d.readUInt32LE(0), X = d.readFloatLE(0x68), Y = d.readFloatLE(0x6c), Z = d.readFloatLE(0x70), h = find(chunks(d.subarray(0x80)), 'MCVT');
    let hole = (r, q) => (d.readUInt16LE(0x3c) >> ((r >> 1) * 4 + (q >> 1))) & 1; if (flags & 0x10000) hole = (r, q) => (d[0x14 + r] >> q) & 1;
    const id = []; for (let k = 0; k < 145; k++) { const r = Math.floor(k / 17), c = k % 17, inner = c > 8; id.push(mesh.vert(X - (r + (inner ? .5 : 0)) * CELL, Y - (inner ? c - 9 + .5 : c) * CELL, Z + h.readFloatLE(k * 4))); }
    for (let r = 0; r < 8; r++) for (let q = 0; q < 8; q++) if (!hole(r, q)) { const a = id[r * 17 + q], e = id[r * 17 + q + 1], f = id[(r + 1) * 17 + q], g = id[(r + 1) * 17 + q + 1], m = id[r * 17 + 9 + q]; mesh.tri(m, e, a); mesh.tri(m, g, e); mesh.tri(m, f, g); mesh.tri(m, a, f); }
    d.pos = [X, Y]; n++; }
  const mc = list.filter((x) => x[0] === 'MCNK').map((x) => x[1]), w = find(list, 'MH2O');
  // El último dato es la zona de fatiga; un trozo sin atributos es todo mar profundo.
  if (w) for (let k = 0; k < 256; k++) { const o = w.readUInt32LE(k * 12), c = w.readUInt32LE(k * 12 + 4), at = w.readUInt32LE(k * 12 + 8); for (let j = 0; j < c; j++) { const e = o + j * 24, vf = w.readUInt16LE(e + 2), max = w.readFloatLE(e + 8), [x, y, W, H] = w.subarray(e + 12, e + 16), bits = w.readUInt32LE(e + 16); const [X, Y] = mc[k].pos; for (let r = 0; r < H; r++) for (let q = 0; q < W; q++) { const bit = r * W + q; if (bits && !((w[bits + (bit >> 3)] >> (bit & 7)) & 1)) continue; water.push([X - (y + r) * CELL, Y - (x + q) * CELL, vf === 2 ? 0 : max, w.readUInt16LE(e), !at || ((w[at + 8 + y + r] >> (x + q)) & 1) === 1]); } } }
  return n; }
export function rot(rx, ry, rz) { const D = Math.PI / 180, [a, b, c] = [ry * D, rx * D, rz * D], [ca, sa, cb, sb, cc, sc] = [Math.cos(a), Math.sin(a), Math.cos(b), Math.sin(b), Math.cos(c), Math.sin(c)]; return [ca * cb, ca * sb * sc - sa * cc, ca * sb * cc + sa * sc, sa * cb, sa * sb * sc + ca * cc, sa * sb * cc - ca * sc, -sb, cb * sc, cb * cc]; }
const models = new Map();
export async function m2(get, id) { if (!models.has(id)) models.set(id, (async () => { const b = await get(id); if (!b) return null; const d = b.toString('latin1', 0, 4) === 'MD21' ? b.subarray(8) : b; const ni = d.readUInt32LE(0xd8), oi = d.readUInt32LE(0xdc), nv = d.readUInt32LE(0xe0), ov = d.readUInt32LE(0xe4); if (!ni) return null; const v = [], i = []; for (let k = 0; k < nv * 3; k++) v.push(d.readFloatLE(ov + k * 4)); for (let k = 0; k < ni; k++) i.push(d.readUInt16LE(oi + k * 2)); return { v, i }; })()); return models.get(id); }
export async function wmo(get, id) { if (!models.has(id)) models.set(id, (async () => { const b = await get(id); if (!b) return null; const l = chunks(b), g = find(l, 'GFID'), n = find(l, 'MOHD').readUInt32LE(4); const v = [], i = []; for (let k = 0; k < n; k++) { const gid = g.readUInt32LE(k * 4); const gb = gid && await get(gid); if (!gb) continue; const s = chunks(find(chunks(gb), 'MOGP').subarray(0x44)); const vt = find(s, 'MOVT'), p1 = find(s, 'MOPY'), p2 = find(s, 'MPY2'), ix = find(s, 'MOVI'), lx = find(s, 'MOVX'); if (!vt || !(ix || lx)) continue; const base = v.length / 3; for (let q = 0; q < vt.length; q += 4) v.push(vt.readFloatLE(q)); const cnt = ix ? ix.length / 6 : lx.length / 12; for (let q = 0; q < cnt; q++) { const f = p1 ? p1[q * 2] : p2 ? p2.readUInt16LE(q * 4) : 0x20; if (!((f & 8) || ((f & 0x20) && !(f & 4)))) continue; for (let e = 0; e < 3; e++) i.push(base + (ix ? ix.readUInt16LE((q * 3 + e) * 2) : lx.readUInt32LE((q * 3 + e) * 4))); } } return { v, i }; })()); return models.get(id); }
export async function objects(get, b, mesh, seen, stats, ids = []) {
  const l = chunks(b), out = [];
  const put = async (load, d, e, wm) => { const uid = d.readUInt32LE(e + 4) + (wm ? 'w' : 'm'); if (seen.has(uid)) return; seen.add(uid); const m = await load(get, d.readUInt32LE(e)); if (!m) return; const f = (k) => d.readFloatLE(e + 8 + k * 4); const R = rot(f(3), f(4), f(5)); const s = wm ? ((d.readUInt16LE(e + 56) & 4) ? d.readUInt16LE(e + 62) / 1024 : 1) : d.readUInt16LE(e + 32) / 1024;
    const base = mesh.p.length / 3, lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (let k = 0; k < m.v.length; k += 3) { const [x, y, z] = [m.v[k] * s, m.v[k + 1] * s, m.v[k + 2] * s]; const q = [f(2) + R[0] * x + R[1] * y + R[2] * z, f(0) + R[3] * x + R[4] * y + R[5] * z, f(1) + R[6] * x + R[7] * y + R[8] * z]; for (let a = 0; a < 3; a++) { lo[a] = Math.min(lo[a], q[a]); hi[a] = Math.max(hi[a], q[a]); } mesh.vert(MID - q[0], MID - q[1], q[2]); } const at = mesh.i.length; for (const k of m.i) mesh.i.push(base + k); ids.push([uid, at, mesh.i.length, d.readUInt32LE(e)]);
    if (wm) { const E = [f(6 + 2), f(6 + 0), f(6 + 1), f(9 + 2), f(9 + 0), f(9 + 1)]; stats.push([d.readUInt32LE(e), Math.max(...lo.map((q, a) => Math.abs(q - Math.min(E[a], E[a + 3]))), ...hi.map((q, a) => Math.abs(q - Math.max(E[a], E[a + 3]))))]); } out.push(uid); };
  const dd = find(l, 'MDDF'), od = find(l, 'MODF'); const job = []; if (dd) for (let e = 0; e < dd.length; e += 36) job.push(put(m2, dd, e, false)); if (od) for (let e = 0; e < od.length; e += 64) job.push(put(wmo, od, e, true)); await Promise.all(job); return out.length; }
