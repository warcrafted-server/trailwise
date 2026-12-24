// Las torres de zepelín se toman por su base: la rampa no siempre está en la malla.
// Escribe Data/Links.lua: barcos, zepelines, tranvía, portales y ascensores. Cada extremo se ajusta al suelo transitable más
// próximo a su altura.   node enlaces.mjs <salida.lua>
// Los barcos y zepelines salen de TaxiPathNode (paradas con espera); el tranvía y el portal, de AreaTrigger. Los ascensores son
// objetos del servidor: van a mano, con su altura comprobada en la malla.
import fs from 'node:fs';
import * as N from './grafo.mjs';
const boat = 210, air = 230;
// [tipo, bando (1 Alianza, 2 Horda, 3 ambos), segundos de espera y viaje, extremo, extremo]; extremo: [mapa, norte, oeste, altura, inglés, español]
const LIST = [
  ['boat', 3, boat, [1, -1006, -3842, 5, 'Ratchet', 'Trinquete'], [0, -14278, 583, 6, 'Booty Bay', 'Bahía del Botín']],
  ['boat', 1, boat, [0, -3905, -586, 5, 'Menethil Harbor', 'Puerto de Menethil'], [1, -4016, -4741, 6, 'Theramore', 'Theramore']],
  ['boat', 1, boat, [0, -3709, -575, 5, 'Menethil Harbor', 'Puerto de Menethil'], [1, 6406, 823, 6, 'Auberdine', 'Auberdine']],
  ['boat', 1, boat, [1, 8532, 1024, 5, "Rut'theran Village", "Aldea Rut'theran"], [1, 6594, 760, 6, 'Auberdine', 'Auberdine']],
  ['boat', 1, 170, [1, 6548, 942, 6, 'Auberdine', 'Auberdine'], [0, -8654, 1344, 6, 'Stormwind', 'Ventormenta']],
  ['boat', 1, 200, [1, -4197, 3287, 5, 'Feathermoon Stronghold', 'Bastión Plumaluna'], [1, -4348, 2444, 6, 'The Forgotten Coast', 'La Costa Olvidada']],
  ['boat', 3, 170, [1, -6933, -4951, 5, 'Steamwheedle Port', 'Puerto Bonvapor'], [0, -8232, -5801, 5, 'Blasted Lands', 'Las Tierras Devastadas']],
  ['zeppelin', 2, air, [0, -12436, 210, 9, "Grom'gol", "Grom'gol"], [1, 1361, -4631, 54, 'Orgrimmar', 'Orgrimmar']],
  ['zeppelin', 2, 420, [0, -12436, 210, 9, "Grom'gol", "Grom'gol"], [0, 2063, 235, 57, 'Undercity', 'Entrañas']],
  ['zeppelin', 2, air, [1, 1318, -4658, 54, 'Orgrimmar', 'Orgrimmar'], [0, 2062, 293, 57, 'Undercity', 'Entrañas']],
  ['zeppelin', 3, air, [2991, 1848, 569, 643, 'Zephras Isle', 'Isla de Zephras'], [0, 545, 424, 107, 'Dalaran', 'Dalaran']],
  ['zeppelin', 3, air, [2991, 1952, 1017, 660, 'Zephras Isle', 'Isla de Zephras'], [1, -802, 367, 188, 'Mulgore', 'Mulgore']],
  ['tram', 1, 170, [0, -8346.5, 514, 96, 'Stormwind', 'Ventormenta'], [0, -4840.3, -1330.5, 507, 'Ironforge', 'Forjaz']],
  ['portal', 3, 5, [1, 8799.4, 969.8, 30, "Rut'theran Village", "Aldea Rut'theran"], [1, 9947.5, 2630, 1318, 'Darnassus', 'Darnassus']],
  ['lift', 3, 25, [1, -1286, 189, 60, '', ''], [1, -1286, 189, 130, '', '']],
  ['lift', 3, 25, [1, -1037, -49, 61, '', ''], [1, -1037, -49, 140, '', '']],
  ['lift', 3, 25, [0, 1595, 188, -40, '', ''], [0, 1595, 188, 55, '', '']],
  ['lift', 3, 25, [0, 1552, 241, -40, '', ''], [0, 1552, 241, 55, '', '']],
  ['lift', 3, 25, [0, 1595, 291, -40, '', ''], [0, 1595, 291, 55, '', '']],
  ['lift', 3, 25, [1, -4670, -1850, -48, '', ''], [1, -4670, -1850, 86, '', '']],
  ['lift', 3, 35, [1, -5390, -2491, -46, '', ''], [1, -5390, -2491, 89, '', '']],
];
const graphs = new Map();
const graph = (m) => { if (!graphs.has(m)) { const g = N.load(m), k = N.components(g.polys); graphs.set(m, { polys: g.polys, ok: (i) => k.size[k.c[i]][1] >= 5000 }); } return graphs.get(m); };
// Punto del borde o interior más próximo de un polígono.
function nearest(p, x, z) { let best = Infinity, at, inside = true; for (let e = 0; e < p.v.length; e++) { const a = p.v[e], b = p.v[(e + 1) % p.v.length], dx = b[0] - a[0], dz = b[1] - a[1]; if (dx * (z - a[1]) - dz * (x - a[0]) > 0) inside = false; const t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz || 1))), q = [a[0] + dx * t, a[1] + dz * t], d = Math.hypot(q[0] - x, q[1] - z); if (d < best) { best = d; at = q; } } return inside ? [0, [x, z]] : [best, at]; }
function snap([m, x, y, h, en, es]) {
  const { polys, ok } = graph(m), [gx, gz] = N.toGrid(x, y); let best = Infinity, r;
  polys.forEach((p, i) => { if (p.a === 1 || p.a === 2 || Math.abs(p.v[0][0] - gx) > 250 || Math.abs(p.v[0][1] - gz) > 250) return; const z = p.v.reduce((s, v) => s + v[2], 0) / p.v.length; if (Math.abs(z - h) > 6 || !ok(i)) return; const [d, at] = nearest(p, gx, gz); if (d < best) { best = d; r = [at, z, p]; } });
  if (!r) return null; const c = r[2].v.reduce((s, v) => [s[0] + v[0] / r[2].v.length, s[1] + v[1] / r[2].v.length], [0, 0]), w = N.toWorld(r[0][0] + (c[0] - r[0][0]) * 0.2, r[0][1] + (c[1] - r[0][1]) * 0.2);
  return { at: [m, Math.round(w[0]), Math.round(w[1]), Math.round(r[1]), en, es], far: Math.round(best * N.CS) };
}
const out = [];
for (const [kind, side, secs, a, b] of LIST) { const p = snap(a), q = snap(b); console.log(kind, a[4] || a.slice(1, 4).join(), p ? `a ${p.far} yd, altura ${p.at[3]}` : 'SIN SUELO', '|', b[4] || b.slice(1, 4).join(), q ? `a ${q.far} yd, altura ${q.at[3]}` : 'SIN SUELO'); if (p && q && p.far < 60 && q.far < 60) { const l = (e) => `{${e.map((v) => JSON.stringify(v)).join(',')}}`; out.push(`{${JSON.stringify(kind)},${side},${secs},a=${l(p.at)},b=${l(q.at)}},`); } }
if (process.argv[2]) fs.writeFileSync(process.argv[2], `local _, NS = ...\n\n-- Generado por tools/navegador/enlaces.mjs. No editar.\nNS.LinkData = {\n${out.join('\n')}\n}\n`);
