# Changelog

Notas de cada versión en español e inglés. Formato [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y versionado [SemVer](https://semver.org/lang/es/). Se genera con `python tools/notas_release.py --changelog` a partir de `docs/notas/`; no se edita a mano.

## [Sin publicar]

## [0.4.0] - 2026-12-28

### English

#### Added
- **Explorer's Diary.** Herbs, ore veins, chests, quests, vendors, trainers and loot are noted down as you play, and they earn you bronze, silver and gold medals: one for each trade and one for each zone. Open it from the minimap button.
- **Ranks,** from Explorer to Legend of Azeroth. Others in your guild and group who have the diary see yours when they point at you.
- **Zones of the week.** Every Wednesday, two zones we know little about are worth double.
- **Share it and seal your medals.** Copy the link, look at the data in your browser, press Send, and paste the code you get back into the diary. On the website you will find your ranking, and which places you were the first to find.
- A dot on the minimap button when there is a newer version of Trailwise.
- "What's coming," with the guide and a place for your suggestions, in the minimap menu and at the top of the options.

#### Changed
- **A clearer minimap:** only the path to your current stop. The next one shows up when you are about to arrive.
- The diary replaces "Share what you found". What you had noted down comes with it, and if you had turned it off, it stays off.
- You will be reminded to share when there is something worth it, and if you say "Not now", not again for a month.

Nothing leaves your computer until you send it. Only places, quests, prices and loot are noted, never your account, realm, guild, chat or other players. Turn it off in Options > AddOns > Trailwise.

### Español

#### Añadido
- **Diario del explorador.** Hierbas, vetas, cofres, misiones, vendedores, instructores y botín se apuntan solos mientras juegas y te dan medallas de bronce, plata y oro: una por cada oficio y otra por cada zona. Se abre desde el botón del minimapa.
- **Rangos,** de Explorador a Leyenda de Azeroth. Los de tu hermandad y tu grupo que tengan el diario ven el tuyo al señalarte.
- **Zonas de la semana.** Cada miércoles, dos zonas de las que sabemos poco valen el doble.
- **Compártelo y sella tus medallas.** Copia el enlace, mira los datos en tu navegador, pulsa Enviar y pega en el diario el código que te da. En la web tienes tu puesto en el ranking y los sitios que encontraste antes que nadie.
- Un punto en el botón del minimapa cuando hay una versión más nueva de Trailwise.
- «Lo que viene», con la guía y un sitio para tus sugerencias, en el menú del minimapa y lo primero de las opciones.

#### Cambiado
- **Un minimapa más claro:** solo el camino hasta la parada a la que vas. El siguiente sale cuando estás a punto de llegar.
- El diario sustituye a «Compartir lo descubierto». Lo que tenías apuntado pasa a él y, si lo habías apagado, sigue apagado.
- El recordatorio para compartir sale cuando merece la pena, y si dices «Ahora no», no vuelve hasta dentro de un mes.

Nada sale de tu ordenador hasta que tú lo envías. Solo se apuntan sitios, misiones, precios y botín, nunca tu cuenta, reino, hermandad, chat ni otros jugadores. Se apaga en Opciones > AddOns > Trailwise.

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
