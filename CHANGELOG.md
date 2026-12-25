# Changelog

Notas de cada versión en español e inglés. Formato [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y versionado [SemVer](https://semver.org/lang/es/). Se genera con `python tools/notas_release.py --changelog` a partir de `docs/notas/`; no se edita a mano.

## [Sin publicar]

## [0.2.0] - 2026-12-25

### English

#### Added
- Share what you discover. While you play, Trailwise notes down the quest spots its map is missing: who gives each quest, who takes it back and where you did it. Click the new minimap button, then **Share what you found**: you get a link, paste it in your browser, see every spot on a map and decide whether to send it. Only quests and coordinates, nothing about your character or account. It can be turned off in the options.
- A minimap button with a menu: share, remove your waypoints, the illustrated guide and the options. No commands to remember. Drag it wherever you like, or hide it in the options.
- Help, in that menu and at the top of the options: the address of our website, with an illustrated guide.
- A short reminder in an inn or a city, every 5 days at most and only when there is enough to share.
- Time to get there under the arrow, next to the distance, at the speed you are going. It can be turned off in the options.
- Choose the color and opacity of the path in the options, separately for the minimap and the world map.
- When you reach a waypoint, the arrow says so before it fades away.

#### Changed
- New icon, a golden arrow you can tell apart at a glance.
- The path has a new look on the world map and the minimap: rounded turns, a soft golden stroke and a dark outline that stands out on any terrain.
- Waypoints use the game's own map marker: gold for the one you are heading to, bronze for the rest.
- On the minimap the path stops just short of each waypoint, so you can see what is there.
- With several stops ahead, the stretch to the next one stands out and the ones after it are thinner and dimmer.
- The texts under the arrow have a soft dark background, so they can be read over snow or sky.

### Español

#### Añadido
- Comparte lo que descubres. Mientras juegas, Trailwise apunta los sitios de misiones que le faltan a su mapa: quién da cada una, quién la recoge y dónde la hiciste. Haz clic en el botón nuevo del minimapa y elige **Compartir lo descubierto**: te da un enlace, lo pegas en tu navegador, ves cada sitio en un mapa y decides si lo envías. Solo misiones y coordenadas, nada de tu personaje ni de tu cuenta. Se puede apagar en las opciones.
- Un botón en el minimapa con un menú: compartir, quitar tus puntos, la guía con imágenes y las opciones. Sin comandos que recordar. Arrástralo adonde quieras u ocúltalo en las opciones.
- Ayuda, en ese menú y al principio de las opciones: la dirección de nuestra web, con una guía con imágenes.
- Un aviso corto en una posada o ciudad, como mucho cada 5 días y solo si hay bastante que compartir.
- Lo que tardarás en llegar, bajo la flecha y junto a la distancia, según a qué velocidad vayas. Se puede apagar en las opciones.
- Elige el color y la opacidad del camino en las opciones, por separado para el minimapa y para el mapa del mundo.
- Al llegar a un punto, la flecha lo dice antes de desvanecerse.

#### Cambiado
- Icono nuevo, una flecha dorada que se distingue de un vistazo.
- El camino tiene otro aspecto en el mapa del mundo y en el minimapa: giros redondeados, trazo dorado suave y borde oscuro que se distingue en cualquier terreno.
- Los puntos usan la marca de mapa del propio juego: dorada la del punto al que vas y de bronce las demás.
- En el minimapa, el camino se para un poco antes de cada punto, para que se vea lo que hay en él.
- Con varias paradas por delante, destaca el tramo hasta la próxima, y los siguientes van más finos y apagados.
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
