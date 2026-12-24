// Qué texturas del suelo son camino. Se reconocen por el nombre; en las zonas que no lo dicen (comprobadas a ojo contra
// el minimapa) van en EXTRA: textura → zonas (AreaTable). Tanaris, Silithus y Las Mil Agujas no tienen caminos dibujados.
const NAME = /road|cobblestone|brick|flagstone|path(?!base)/i;
const EXTRA = {
  'desolace/desolacecracks': [405], 'stonetalon mts/stonetalonsand': [406], 'the badlands/badlandssand': [3],
  'burningstepps/burningsteppscharcoal01': [51], 'deadwind pass/deadwindpassshale': [41], 'feralas/feralassand': [490],
};
export const isRoad = (name, zone) => NAME.test(name) || !!EXTRA[name]?.includes(zone);
