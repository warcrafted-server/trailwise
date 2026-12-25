# Changelog

Notas de cada versión en español e inglés. Formato [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y versionado [SemVer](https://semver.org/lang/es/). Se genera con `python tools/notas_release.py --changelog` a partir de `docs/notas/`; no se edita a mano.

## [Sin publicar]

## [0.2.0] - 2026-12-25

### English

#### Added
- Time to get there under the arrow, next to the distance, at the speed you are going. It can be turned off in the options.
- When you reach a waypoint, the arrow says so before it fades away.

#### Changed
- The path has a new look on the world map and the minimap: rounded turns, a soft golden stroke and a dark outline that stands out on any terrain.
- Waypoints use the game's own map marker: gold for the one you are heading to, bronze for the rest.
- The texts under the arrow have a soft dark background, so they can be read over snow or sky.

### Español

#### Añadido
- Lo que tardarás en llegar, bajo la flecha y junto a la distancia, según a qué velocidad vayas. Se puede apagar en las opciones.
- Al llegar a un punto, la flecha lo dice antes de desvanecerse.

#### Cambiado
- El camino tiene otro aspecto en el mapa del mundo y en el minimapa: giros redondeados, trazo dorado suave y borde oscuro que se distingue en cualquier terreno.
- Los puntos usan la marca de mapa del propio juego: dorada la del punto al que vas y de bronce las demás.
- Los textos bajo la flecha llevan un fondo oscuro suave, para leerlos sobre la nieve o el cielo.

## [0.1.1] - 2026-12-25

### English

#### Fixed
- In Stormwind the path could cut straight under the houses. It now follows the streets and bridges, and hidden ground with no way out is ignored everywhere.

#### Changed
- The path on the world map shows its turns in more detail, which you will notice most inside cities.

### Español

#### Corregido
- En Ventormenta el camino podía ir en línea recta por debajo de las casas. Ahora sigue las calles y los puentes, y los suelos ocultos sin salida se descartan en todas partes.

#### Cambiado
- El camino en el mapa del mundo muestra los giros con más detalle; donde más se nota es en las ciudades.

## [0.1.0] - 2026-12-25

### English

#### Added
- Walking directions over the real terrain of WoW Forever: around mountains and walls, along roads and bridges, and across water where the swim is short.
- Arrow to the next turn, with destination and walking distance; size, opacity and texts can be changed.
- The path on the world map and the minimap, updated as you move.
- Waypoints with /way or Alt+click on the map, kept between sessions.
- Without TomTom installed, addons that use it (such as Questie) set their waypoints here. With TomTom, Trailwise walks you to whatever its arrow points at.

### Español

#### Añadido
- Indicaciones a pie por el terreno real de WoW Forever: rodea montañas y muros, sigue caminos y puentes y cruza el agua por donde es corto.
- Flecha hacia el siguiente giro, con destino y distancia andando; se pueden cambiar tamaño, opacidad y textos.
- El camino en el mapa del mundo y en el minimapa, que se rehace mientras te mueves.
- Puntos con /way o Alt+clic en el mapa, que se conservan al salir.
- Sin TomTom instalado, los addons que lo usan (como Questie) ponen aquí sus puntos. Con TomTom, Trailwise te lleva al punto que señale su flecha.
