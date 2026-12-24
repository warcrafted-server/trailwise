// Lectura de archivos por su número: primero raw/, luego la instalación local y por último la red.
import fs from 'node:fs';
import zlib from 'node:zlib';
import { openLocal } from './local.mjs';

function unpack(b) {
  const head = b.readUInt32BE(4);
  const part = (d) => { if (d[0] === 0x4e) return d.subarray(1); if (d[0] === 0x5a) return zlib.inflateSync(d.subarray(1)); throw new Error('bloque ' + d[0]); };
  if (!head) return part(b.subarray(8));
  const n = b.readUIntBE(9, 3), out = []; let p = head;
  for (let i = 0; i < n; i++) { const s = b.readUInt32BE(12 + i * 24); out.push(part(b.subarray(p, p + s))); p += s; }
  return Buffer.concat(out);
}
// save: guarda en raw/ lo leído (los archivos de texturas ocupan mucho y no conviene).
export function openStore({ get, client }, dir = 'C:/Wow/World of Warcraft/Data/data') {
  const local = openLocal(dir), from = { disco: 0, local: 0, red: 0, falta: 0 };
  async function read(id, save = true) {
    const file = `raw/${id}`;
    if (fs.existsSync(file)) { from.disco++; return fs.readFileSync(file); }
    const k = client.getContentKeysByFileDataID(id);
    if (!k?.length) { from.falta++; return null; }
    const keys = client.preload.encoding.cKey2EKey.get(k[0].cKey);
    for (const e of typeof keys === 'string' ? [keys] : keys || []) {
      try { const b = local.read(e); if (b) { const d = unpack(b); if (d.length === client.preload.encoding.cKey2FileSize.get(k[0].cKey)) { if (save) fs.writeFileSync(file, d); from.local++; return d; } } } catch { /* cifrado o incompleto: se pide a la red */ }
    }
    for (let t = 0; t < 4; t++) try { const b = await get(id); from.red++; return b; } catch { await new Promise((r) => setTimeout(r, 2000 * (t + 1))); }
    from.falta++; fs.appendFileSync('faltan.txt', id + '\n'); return null;
  }
  return { read, from };
}
