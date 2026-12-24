// Reúne en raw/ toda la geometría de los mapas abiertos. Se puede cortar y relanzar: solo pide lo que falte.
//   node descargar.mjs [carpeta de datos del juego]
import fs from 'node:fs';
import * as G from './geometria.mjs';
import { openStore } from './almacen.mjs';

const MAPS = { 0: 775971, 1: 782779, 2991: 7198644, 2995: 7245741 };
const DIR = process.argv[2] || 'C:/Wow/World of Warcraft/Data/data';
const { get, client } = await G.open();
const store = openStore({ get, client }, DIR), fetchFile = store.read, from = store.from, T = Date.now();

const seen = new Set(), queue = [];
const add = (id, kind) => { if (id && !seen.has(id)) { seen.add(id); queue.push([id, kind]); } };
for (const [map, wdt] of Object.entries(MAPS)) {
  const t = await G.tiles(fetchFile, wdt);
  fs.writeFileSync(`mapa-${map}.json`, JSON.stringify([...t]));
  console.log('mapa', map, 'casillas', t.size);
  for (const e of t.values()) { add(e.root, 'root'); add(e.obj, 'obj'); }
}
const find = (l, t) => l.find((x) => x[0] === t)?.[1];
async function handle([id, kind]) {
  const b = await fetchFile(id); if (!b) return;
  if (kind === 'obj') { const l = G.chunks(b), m = find(l, 'MDDF'), w = find(l, 'MODF'); for (let e = 0; m && e < m.length; e += 36) add(m.readUInt32LE(e), 'm2'); for (let e = 0; w && e < w.length; e += 64) add(w.readUInt32LE(e), 'wmo'); }
  if (kind === 'wmo') { const l = G.chunks(b), g = find(l, 'GFID'), n = find(l, 'MOHD')?.readUInt32LE(4) || 0; for (let k = 0; g && k < n; k++) add(g.readUInt32LE(k * 4), 'grupo'); }
}
let done = 0, busy = 0;
const report = () => console.log(new Date().toLocaleTimeString(), done, '/', seen.size, JSON.stringify(from), Math.round((Date.now() - T) / 1000) + ' s');
const timer = setInterval(report, 30000);
await Promise.all(Array.from({ length: 8 }, async () => { for (;;) { const job = queue.shift(); if (!job) { if (!busy) return; await new Promise((r) => setTimeout(r, 50)); continue; } busy++; try { await handle(job); } catch (e) { fs.appendFileSync('fallos.txt', job + ' ' + e.message + '\n'); } busy--; done++; } }));
clearInterval(timer); report(); console.log('COMPLETO'); process.exit(0);
