# Trailwise

Addon exclusivo para **WoW Forever** que te lleva a pie de un sitio a otro por el terreno de verdad: rodea montañas y muros, usa caminos y puentes y cruza el agua por donde es corto. Autor: WarCrafted. [English version](README.en.md)

## Qué hace

- **Flecha** hacia el siguiente giro del camino, no hacia el destino en línea recta, con la distancia andando y lo que tardarás.
- **Camino dibujado** en el mapa del mundo y en el minimapa.
- **Se rehace solo** cuando te desvías: nunca te manda volver atrás para retomar la línea.
- **Ruta de misiones:** ordena tus misiones en un recorrido corto y te lleva de una a otra, con una barra, una lista que puedes reordenar y los mismos números en el mapa. Le basta el registro del juego; con Questie conoce todos los sitios.
- **Puntos** con Alt+clic en el mapa. Se conservan al salir del juego.
- **Diario del explorador:** hierbas, vetas, cofres, misiones, vendedores, instructores y botín se apuntan solos y te dan medallas y un rango. Si quieres, lo compartes desde el navegador y sellas tus medallas en la [web](https://campfire.techmarc.es/es/ranking). Ver «Qué se apunta».
- **Compatible con otros addons:** los puntos que pone Questie salen en Trailwise.

Guía con imágenes: <https://campfire.techmarc.es/trailwise>

## Requisitos

- WoW Forever (cliente `_forever_`, Interface 16001). No necesita ningún otro addon.

## Instalación

Desde la aplicación de CurseForge. A mano: descomprime el ZIP en `World of Warcraft/_forever_/Interface/AddOns/`. Tienen que quedar cinco carpetas: `Trailwise` y sus cuatro mapas (`Trailwise_Map_EasternKingdoms`, `Trailwise_Map_Kalimdor`, `Trailwise_Map_ZephrasIsle` y `Trailwise_Map_HyjalCrater`). Cada mapa se carga solo al necesitarlo; si falta uno, allí no hay camino.

## Uso

| Dónde | Qué hace |
|---|---|
| Clic en el botón del minimapa | Menú: ruta de misiones, diario del explorador, compartir, quitar puntos, guía y opciones |
| Ratón sobre la barra de la ruta | Las próximas paradas |
| Clic en la barra | La lista entera: arrastra para reordenar, clic derecho para ir allí primero |
| Alt+clic en el mapa | Marca un punto |
| Clic en un punto del mapa | Ir a ese. Con el botón derecho, se quita |
| Ctrl+arrastrar la flecha o la barra | La mueve. Clic derecho en la flecha: quita el punto actual |

Los comandos son solo un atajo:

| Orden | Qué hace |
|---|---|
| `/way 45.2 61.8 nombre` | Marca un punto en tu zona y te lleva |
| `/way clear` | Quita todos los puntos |
| `/trailwise` | Abre las opciones |
| `/trailwise ayuda` | Dirección de la guía con imágenes |
| `/trailwise compartir` | Enlace con lo que has descubierto |

## Qué se apunta

El diario del explorador guarda en tu ordenador, en los ajustes del addon:

- Dónde están las hierbas, las vetas, los cofres y los objetos que abres; quién da y recoge cada misión y dónde se hace; los vendedores y los instructores, con lo que venden o enseñan y su precio; y qué botín lleva cada enemigo.
- Un número al azar para no contar dos veces lo tuyo.

Nunca se apunta tu cuenta, el reino, la hermandad, el chat ni nada de otros jugadores. Nada sale del ordenador hasta que copias el enlace y pulsas «Enviar» en la web, donde antes ves los datos y eliges si aparece el nombre de tu personaje. A los de tu hermandad y tu grupo que lleven el diario les llegan tu rango y el último resumen de la web, con los mensajes ocultos del juego.

Se apaga en Opciones > AddOns > Trailwise, «Apuntar lo que descubro». Vale para todos los addons de Campfire que tengan el diario: comparten lo apuntado y solo trabaja uno.

## Idiomas

Español e inglés.

## Desarrollo

```
pip install lupa
python tests/run.py              # todas las pruebas, con los mapas reales
python tools/enlazar.py dev      # enlaza el repositorio en AddOns
python tools/empaquetar.py       # crea el ZIP en dist/
```

Cómo funciona y cómo se generan los mapas: [docs/DATOS.md](docs/DATOS.md). Para usarlo desde otro addon: [docs/API.md](docs/API.md).

## Cambios

Consulta el [CHANGELOG](CHANGELOG.md).

## Créditos y licencia

**Trailwise** está desarrollado y mantenido por **WarCrafted**.
Copyright (C) 2026 WarCrafted.

Licencia [WNCL-TP-1.0](LICENSE): puedes usarlo, estudiarlo, modificarlo y compartirlo gratis con fines no comerciales. Venderlo o cualquier uso comercial requiere permiso por escrito. Solo cubre el material propio; los componentes de terceros conservan su licencia.

Las copias y los forks deben conservar esta atribución y enlazar a https://github.com/warcrafted-server/trailwise.

### Material de terceros

Los mapas (`Maps/`) están calculados a partir del terreno de World of Warcraft, y los nombres de lugares son del juego: datos de World of Warcraft (c) Blizzard Entertainment. Proyecto no afiliado con Blizzard.

No contiene código de otros addons. Las herramientas que generan los mapas usan bibliotecas de npm (`recast-navigation` y `@rhyster/wow-casc-dbc`, ambas MIT) que no se incluyen aquí.
