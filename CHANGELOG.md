# Changelog

Notas de cada versión en español e inglés. Formato [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y versionado [SemVer](https://semver.org/lang/es/). Se genera con `python tools/notas_release.py --changelog` a partir de `docs/notas/`; no se edita a mano.

## [Sin publicar]

## [0.3.0] - 2026-12-27

### English

#### Added
- **Quest route.** Trailwise sorts your quests into one short route and walks you from one to the next. It starts on its own and works with the game's quest log alone. With Questie it also knows every spot of each objective and every turn-in.
- A bar with the stop you are heading to. Hover over it to see the next ones, click it for the whole list. Its buttons skip a stop, ignore a quest or go back.
- The list of stops. Drag them into the order you want, right-click one to go there first, or click it to open the quest. What is left out says why.
- Order numbers on the world map, the same as in the list, with a "?" where you turn something in. Point at a quest in the log and its number lights up. Quests done in the same area go together, with its outline on the map.
- A minimap button with everything in one menu: quest route, sharing, waypoints, illustrated guide and options. No commands to remember.
- Time to get there under the arrow, next to the distance, at the speed you are going.
- Share what you discover. Trailwise notes down the quest spots its map is missing and gives you a link. You see every spot on a map and decide whether to send it: quests and coordinates only, plus your character's name if you choose to appear in the ranking. A short reminder shows up in inns and cities, every 5 days at most, and it can be turned off.
- Options for the route (levels, elite and group quests, your zone first) and for the color and opacity of the path, separately for the map and the minimap.

#### Changed
- The path has a new look: rounded turns, a soft golden stroke and a dark outline that stands out on any terrain. The stretch to the next stop stands out from the ones after it.
- Waypoints use the game's own map marker, and the arrow tells you when you arrive.
- In the game's AddOns list, the four maps now sit inside Trailwise, under a heading you can fold. Their folders are named after each place (Trailwise_Map_Kalimdor) instead of a number. If you installed 0.1.0 by hand, you can delete the old Trailwise_0, Trailwise_1, Trailwise_2991 and Trailwise_2995.
- New icon.

#### Fixed
- In Stormwind the path could cut straight under the houses. It now follows the streets and bridges.

#### Removed
- What Trailwise did only when TomTom was installed (copying its arrow). Trailwise always uses its own waypoints.

### Español

#### Añadido
- **Ruta de misiones.** Trailwise ordena tus misiones en una sola ruta corta y te lleva andando de una a otra. Empieza sola y le basta el registro de misiones del juego. Con Questie conoce además todos los sitios de cada objetivo y de cada entrega.
- Una barra con la parada a la que vas. Pasa el ratón por encima para ver las siguientes y haz clic para ver la lista entera. Con sus botones saltas una parada, ignoras una misión o vuelves atrás.
- La lista de paradas. Arrástralas para ponerlas en el orden que quieras, haz clic derecho en una para ir allí primero o clic para abrir la misión. Lo que queda fuera dice por qué.
- Números de orden en el mapa del mundo, los mismos que en la lista, con un «?» donde entregas algo. Señala una misión en el registro y su número se enciende. Las misiones que se hacen en el mismo sitio van juntas, con su contorno en el mapa.
- Un botón en el minimapa con todo en un menú: ruta de misiones, compartir, puntos, guía con imágenes y opciones. Sin comandos que recordar.
- Lo que tardarás en llegar, bajo la flecha y junto a la distancia, según a qué velocidad vayas.
- Comparte lo que descubres. Trailwise apunta los sitios de misiones que le faltan a su mapa y te da un enlace. Ves cada sitio en un mapa y decides si lo envías: solo misiones y coordenadas, y el nombre de tu personaje si eliges salir en el ranking. Un aviso corto sale en posadas y ciudades, como mucho cada 5 días, y se puede apagar.
- Opciones de la ruta (niveles, misiones de élite y de grupo, primero tu zona) y del color y la opacidad del camino, por separado para el mapa y el minimapa.

#### Cambiado
- El camino tiene otro aspecto: giros redondeados, trazo dorado suave y borde oscuro que se distingue en cualquier terreno. El tramo hasta la próxima parada destaca sobre los siguientes.
- Los puntos usan la marca de mapa del propio juego, y la flecha te avisa al llegar.
- En la lista de addons del juego, los cuatro mapas van ahora dentro de Trailwise, bajo un título que se puede plegar. Sus carpetas llevan el nombre de cada sitio (Trailwise_Map_Kalimdor) en vez de un número. Si instalaste la 0.1.0 a mano, puedes borrar las antiguas Trailwise_0, Trailwise_1, Trailwise_2991 y Trailwise_2995.
- Icono nuevo.

#### Corregido
- En Ventormenta el camino podía ir en línea recta por debajo de las casas. Ahora sigue las calles y los puentes.

#### Eliminado
- Lo que Trailwise hacía solo con TomTom instalado (seguir a su flecha). Trailwise usa siempre sus propios puntos.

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
