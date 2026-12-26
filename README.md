# Trailwise

Addon exclusivo para **WoW Forever** que te lleva a pie de un sitio a otro por el terreno de verdad: rodea montañas y muros, usa caminos y puentes y cruza el agua por donde es corto. Autor: WarCrafted. [English version](README.en.md)

## Qué hace

- **Flecha** hacia el siguiente giro del camino, no hacia el destino en línea recta, con la distancia andando y lo que tardarás.
- **Camino dibujado** en el mapa del mundo y en el minimapa.
- **Se rehace solo** cuando te desvías: nunca te manda volver atrás para retomar la línea.
- **Ruta de misiones:** ordena tus misiones en un recorrido corto y te lleva de una a otra, con una barra, una lista que puedes reordenar y los mismos números en el mapa. Le basta el registro del juego; con Questie conoce todos los sitios.
- **Puntos** con Alt+clic en el mapa. Se conservan al salir del juego.
- **Comparte lo que descubres:** apunta los sitios de misiones que aún faltan en su mapa y, si quieres, los envías desde el navegador. Solo misiones y coordenadas, nada de tu personaje.
- **Compatible con otros addons:** si no tienes TomTom, los que ponen puntos en TomTom (como Questie) los ponen en Trailwise. Si lo tienes, Trailwise te lleva por el terreno al punto que señale su flecha.

Guía con imágenes: <https://campfire.techmarc.es/trailwise>

## Requisitos

- WoW Forever (cliente `_forever_`, Interface 16001). No necesita ningún otro addon.

## Instalación

Desde la aplicación de CurseForge. A mano: descomprime el ZIP en `World of Warcraft/_forever_/Interface/AddOns/`. Tienen que quedar cinco carpetas: `Trailwise` y sus cuatro mapas (`Trailwise_0`, `Trailwise_1`, `Trailwise_2991` y `Trailwise_2995`). Cada mapa se carga solo al necesitarlo.

## Uso

| Dónde | Qué hace |
|---|---|
| Clic en el botón del minimapa | Menú: ruta de misiones, compartir, quitar puntos, guía y opciones |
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
| `/trailwise compartir` | Enlace con los sitios de misiones que has descubierto |

Con TomTom instalado, los puntos se ponen y se quitan en TomTom. Verás las dos flechas; la de TomTom se puede apagar en sus opciones.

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
