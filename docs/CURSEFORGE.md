# Ficha de CurseForge

## Datos

| Campo | Valor |
|---|---|
| Nombre | Trailwise – Smart Pathfinding |
| Juego / tipo | World of Warcraft → Addons |
| Categorías | Map & Minimap (principal), Quests & Leveling |
| Versión de juego | WoW Forever 1.60.1 (Interface 16001) |
| Licencia | Pendiente de decidir |
| Código e incidencias | https://github.com/warcrafted-server/trailwise y `/issues` |
| Project ID | Pendiente (al crear el proyecto) |

## Resumen

**English:** An arrow and a path that follow the real terrain: around mountains, along roads and bridges, on the map and minimap. Set waypoints with /way or Alt+click. No TomTom needed.

**Español:** Una flecha y un camino que siguen el terreno real: rodean montañas y usan caminos y puentes, en el mapa y el minimapa. Marca puntos con /way o Alt+clic. Sin TomTom.

## Descripción (inglés)

**Trailwise knows the way.** Most arrows point straight at your destination and leave the mountain in between to you. Trailwise works out a path you can actually walk and points at the next turn.

- Goes around mountains, cliffs and walls; uses roads and bridges; swims only where it pays off.
- Draws the path on the world map and the minimap.
- Adapts as you move: wander off and it finds a new way from where you are.
- Shows the walking distance, not the straight line.
- Waypoints with `/way 45.2 61.8 name` or Alt+click on the map, kept between sessions.
- No TomTom? Addons that use it, such as Questie, set their waypoints in Trailwise. Got TomTom? Trailwise stays out of its way.

Options: `/trailwise`. English and Spanish. Each continent loads only when needed.

**This is an early version and it will grow often.** Found a spot where the path is wrong? Tell us the zone and coordinates.

## Descripción (español)

**Trailwise conoce el camino.** Casi todas las flechas apuntan en línea recta al destino y la montaña de en medio es cosa tuya. Trailwise busca un camino que se puede andar y apunta al siguiente giro.

- Rodea montañas, riscos y muros; usa caminos y puentes; nada solo donde compensa.
- Dibuja el camino en el mapa del mundo y en el minimapa.
- Se adapta mientras te mueves: si te desvías, busca otro camino desde donde estés.
- Dice la distancia andando, no la línea recta.
- Puntos con `/way 45.2 61.8 nombre` o Alt+clic en el mapa, que se conservan al salir.
- ¿Sin TomTom? Los addons que lo usan, como Questie, ponen sus puntos en Trailwise. ¿Con TomTom? Trailwise le deja su sitio.

Opciones: `/trailwise`. En español e inglés. Cada continente se carga solo al necesitarlo.

**Es una de las primeras versiones y crecerá a menudo.** ¿Un sitio donde el camino está mal? Dinos la zona y las coordenadas.

## Imágenes

| Archivo | Qué enseña | Estado |
|---|---|---|
| `docs/img/trailwise-0.1.0-mapa.png` (principal) | El mapa con un camino que rodea una montaña | Falta: con Trailwise solo, sin paradas numeradas de Uniframe |
| `docs/img/trailwise-0.1.0-flecha.png` | La flecha: verde de frente, dorada de lado y roja a la espalda | Hecha |
| `docs/img/trailwise-0.1.0-minimapa.png` | El camino en el minimapa | Hecha |
| `docs/img/trailwise-0.1.0-opciones.png` | La página de opciones | Falta |

## Primera subida

1. Crear el proyecto en <https://authors.curseforge.com> con los datos y el logo de arriba.
2. Copiar el Project ID a `## X-Curse-Project-ID` de `Trailwise.toc` y ejecutar `python tools/toc_dev.py`.
3. Crear una clave en <https://www.curseforge.com/account/api-tokens> y guardarla en GitHub: Settings → Secrets and variables → Actions → New repository secret, con el nombre `CF_API_KEY`. Nunca en el repositorio ni en el chat.
4. Cuando se pida, el tag `v0.1.0` empaqueta y sube a CurseForge y a GitHub.
5. Comprobar en CurseForge el registro de cambios en los dos idiomas y que el ZIP trae las cinco carpetas.

## Estado

| Qué | Estado |
|---|---|
| Textos en los dos idiomas | Hechos |
| Logo e icono | Hechos (imagen del usuario, `tools/preparar_icono.py`) |
| Licencia | Propuesta; espera autorización |
| Capturas | Dos hechas; faltan el mapa y las opciones |
| Project ID y clave | Esperan al usuario |
| Prueba en el juego | Hecha; falta con Questie y con TomTom |
