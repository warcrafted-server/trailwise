import * as G from './geometria.mjs';
const T = Date.now(), { get } = await G.open(); const t = await G.tiles(get, 775971); const mesh = new G.Mesh(), water = [], seen = new Set(), st = []; const [cx, cy] = [36, 49];
for (let x = cx - 1; x <= cx + 1; x++) for (let y = cy - 1; y <= cy + 1; y++) { const e = t.get(`${x},${y}`); if (!e) continue; G.terrain(await get(e.root), mesh, water); const n = await G.objects(get, await get(e.obj), mesh, seen, st); console.error(x, y, 'objetos', n, Date.now() - T); }
console.error('vertices', mesh.p.length / 3, 'triangulos', mesh.i.length / 3, 'agua', water.length); console.error('desvio de cajas de edificio (yd):', st.map((q) => q[1].toFixed(1)).join(' '));
import fs from 'node:fs'; fs.writeFileSync('m.pos', Buffer.from(new Float32Array(mesh.p).buffer)); fs.writeFileSync('m.idx', Buffer.from(new Uint32Array(mesh.i).buffer)); fs.writeFileSync('m.wat', JSON.stringify(water)); process.exit(0);
