# Changelog

Notas de cada versión en español e inglés. Formato [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y versionado [SemVer](https://semver.org/lang/es/). Se genera con `python tools/notas_release.py --changelog` a partir de `docs/notas/`; no se edita a mano.

## [Sin publicar]

## [0.3.0] - 2026-12-26

### English

#### Added
- Quest route. Trailwise sorts your quests into a short round and walks you from one to the next. It works with the quest log alone; with Questie it also knows every spot of each objective and every turn-in.
- A bar with the stop you are heading to: hover over it for the next ones, click it for the whole list. Buttons to skip a stop, ignore a quest or go back.
- The list of stops: drag them into the order you want, right-click one to go there first, click it to open the quest and see it on the map. What is left out says why.
- Order numbers on the world map, the same ones as in the list, with a "?" next to the ones where you turn something in. Point at a quest in the log and its number lights up.
- Quests done in the same area go together, with its outline on the map.
- Your waypoints join the route: each new one goes first.
- The ranking on our web page: when you send what you discovered, you can choose to appear with your character's name. Without choosing it, no name is sent.
- Options for the route: which quests go in by level, elite and group quests, your zone first or all of them in a row, the size of the bar and what the map shows. It can be turned off there or from the minimap button.

#### Removed
- What Trailwise did only when TomTom was installed (copying its arrow). Trailwise always uses its own waypoints.

### Español

#### Añadido
- Ruta de misiones. Trailwise ordena tus misiones en un recorrido corto y te lleva andando de una a otra. Le basta el registro de misiones; con Questie conoce además todos los sitios de cada objetivo y de cada entrega.
- Una barra con la parada a la que vas: pasa el ratón por encima para ver las siguientes y haz clic para ver la lista entera. Con botones para saltar una parada, ignorar una misión o volver atrás.
- La lista de paradas: arrástralas para ponerlas en el orden que quieras, haz clic derecho en una para ir allí primero y clic para abrir la misión y verla en el mapa. Lo que queda fuera dice por qué.
- Números de orden en el mapa del mundo, los mismos que en la lista, con un «?» al lado de los sitios donde entregas algo. Señala una misión en el registro y su número se enciende.
- Las misiones que se hacen en el mismo sitio van juntas, con su contorno en el mapa.
- Tus puntos se suman a la ruta: cada punto nuevo va el primero.
- El ranking de la web: al enviar lo que has descubierto puedes elegir salir con el nombre de tu personaje. Si no lo eliges, no se envía ningún nombre.
- Opciones de la ruta: qué misiones entran por nivel, las de élite y de grupo, primero tu zona o todas encadenadas, el tamaño de la barra y qué se dibuja en el mapa. Se apaga ahí o desde el botón del minimapa.

#### Eliminado
- Lo que Trailwise hacía solo con TomTom instalado (seguir a su flecha). Trailwise usa siempre sus propios puntos.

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
