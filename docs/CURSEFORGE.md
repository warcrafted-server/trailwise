# Ficha de CurseForge

## Datos

| Campo | Valor |
|---|---|
| Nombre | Trailwise – Quest Route & Smart Pathfinding |
| Juego / tipo | World of Warcraft → Addons |
| Categorías | Map & Minimap (principal), Quests & Leveling |
| Versión de juego | WoW Forever 1.60.1 (Interface 16001) |
| Licencia | «Other» → WNCL-TP-1.0, https://github.com/warcrafted-server/trailwise/blob/master/LICENSE |
| Wiki | https://campfire.techmarc.es/trailwise |
| Source | https://github.com/warcrafted-server/trailwise |
| Issues | El propio de CurseForge |
| Website (Social links) | https://campfire.techmarc.es |
| Donaciones | Buy Me a Coffee: https://buymeacoffee.com/campfireaddons |
| Project ID | 1901995 |

## Resumen

**English:** Your quests in one short route, and the way to walk it: an arrow and a path over the real terrain, on the map and minimap. Drag stops to reorder them. No other addon needed.

**Español:** Tus misiones en una sola ruta corta y el camino para andarla: una flecha y un trazo por el terreno real, en el mapa y el minimapa. Arrastra las paradas para cambiar el orden. No necesita otro addon.

## Descripción

[CURSEFORGE_DESCRIPCION.md](CURSEFORGE_DESCRIPCION.md): se copia y se pega entera, con el editor en modo Markdown. Inglés primero (lo exige CurseForge) y comandos en **negrita**, nunca entre acentos graves. Las láminas se generan en el repositorio de la web (`herramientas/laminas.py`) y se sirven desde `https://campfire.techmarc.es/curseforge/`: al cambiarlas allí cambian aquí sin tocar el texto.

Resumen, descripción e imágenes son los de la 0.3.0 (ruta de misiones): se pegan al publicarla, y a la vez se despliega la web, que sirve las láminas.

## Imágenes

Imágenes de 1280×720 (CurseForge las enseña en 16:9 y rellena de gris lo que no mida eso), generadas en el repositorio de la web, carpeta `curseforge/trailwise/`. En este orden; la primera es la principal.

| Archivo | Título en CurseForge |
|---|---|
| `trailwise-1.jpg` | Your quests in one short route |
| `trailwise-2.jpg` | Every stop in a list you can reorder |
| `trailwise-3.jpg` | The arrow: ahead, turn, behind you |
| `trailwise-4.jpg` | On your minimap |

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
| Licencia | Aplicada: WNCL-TP-1.0 |
| Capturas | Hechas |
| Project ID | Hecho: 1901995 |
| Clave `CF_API_KEY` en GitHub | Puesta por el usuario |
| Prueba en el juego | Hecha |
