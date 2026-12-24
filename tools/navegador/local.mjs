// Lee archivos del almacén local del juego (CASC) por su clave codificada; lo que no esté instalado devuelve null.
import fs from 'node:fs';
import path from 'node:path';

export function openLocal(dir) {
  const index = new Map(), newest = new Map();
  for (const f of fs.readdirSync(dir).filter((n) => n.endsWith('.idx')).sort()) newest.set(f.slice(0, 2), f);
  for (const f of newest.values()) {
    const b = fs.readFileSync(path.join(dir, f));
    const size = b.readUInt32LE(0x20);
    for (let p = 0x28; p + 18 <= 0x28 + size; p += 18) {
      const hi = b[p + 9], lo = b.readUInt32BE(p + 10);
      index.set(b.toString('hex', p, p + 9), [(hi << 2) | (lo >>> 30), lo & 0x3fffffff, b.readUInt32LE(p + 14)]);
    }
  }
  const files = new Map();
  return {
    size: index.size,
    read(eKey) {
      const e = index.get(eKey.slice(0, 18));
      if (!e) return null;
      if (!files.has(e[0])) files.set(e[0], fs.openSync(path.join(dir, `data.${String(e[0]).padStart(3, '0')}`), 'r'));
      const b = Buffer.alloc(e[2] - 30);
      fs.readSync(files.get(e[0]), b, 0, b.length, e[1] + 30);
      return b.readUInt32BE(0) === 0x424c5445 ? b : null;
    },
  };
}
