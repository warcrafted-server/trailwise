# Cómo funciona

- **Mapas** (`Maps/Trailwise_Map_<nombre>/Data.lua`; qué nombre es cada número de mapa, en `Core/Guide.lua`): malla de polígonos transitables sacada de la geometría del cliente, comprimida por casillas y cargada bajo demanda. Van en el repositorio porque la publicación automática los necesita; solo cambian cuando un parche cambia el terreno.
- **Búsqueda en dos niveles** (`Core/Search.lua`): primero una red gruesa de pasos entre sectores de 178 yd (45.000 en los dos continentes) y después A* sobre polígonos en el tramo cercano, con el camino tensado por el embudo. El trabajo se reparte entre fotogramas (unos 5 ms como mucho en las pruebas).
- **Repaso** (`Core/Polish.lua`): mueve los giros mientras el camino se abarate y los separa de las esquinas.
- **Seguimiento** (`Core/Guide.lua`): mientras andas se vuelve a trazar desde donde estés hasta un punto lejano; cada 15 s se mira si hay un camino mejor.
- El juego no da la altura del personaje: con varios pisos se sigue el del último trazado.

## Sitios de misiones y cómo se comparten

- **Ruta de misiones** (`Route/`): `Plan.lua` calcula (qué misiones entran, zonas y orden), `Route.lua` lleva la parada actual, los puntos y la guía, y `Bar.lua`, `List.lua` y `Map.lua` son lo que se ve.
- **Lo que ya tenemos** (`Data/World.lua`): sitios de cada misión, sacados solo de lo observado jugando. Lo genera `python tools/mundo.py <wowdata/datos/obs.sqlite>`. Cada dato (quién la da, quién la recoge, cada objetivo) lleva la marca de completo o de que aún faltan sitios. Un objetivo está completo con tres sitios distintos.
- **Lo que falta** (`Core/Learn.lua`): al jugar se compara cada sitio con esa lista. Si está completo no se apunta; si falta, se guarda en `TrailwiseDB.world.found`. Lo ya compartido pasa a `sent` y no se vuelve a pedir. Al actualizar, lo que ya viene completo se olvida.
- **El enlace** (`Core/Share.lua`): `<web>#trailwise.1.versión~compilación~instalación~misión.clase.mapa.x.y.quién~…`, o `trailwise.1z.` y lo mismo comprimido (deflate sin cabecera, base64 para direcciones), que es lo normal. Hasta 1.000 sitios por enlace (unos 16.000 caracteres); si hay más, la ventana ofrece el siguiente. `clase`: `a` la da, `t` la recoge, `1`, `2`… objetivo. `x`, `y`: milésimas de mapa. `quién`: `n` PNJ u `o` objeto con su número, o vacío. `instalación`: ocho cifras al azar para no contar dos veces al mismo; no salen del personaje ni de la cuenta. Detrás va `!` y el nombre del personaje (UTF-8 en hexadecimal): la web pregunta si se quiere salir en el ranking y, si no, lo quita antes de enviar. Lo que va tras `#` no llega al servidor hasta pulsar «Enviar».

## Lo que se estrena más adelante

El código de vuelos, barcos, ascensores, peligro, cuerpo, enemigos, bajadas y atascos ya está, apagado en la tabla `LATER` de `Core/Options.lua`. Para estrenar algo: quitar sus claves de esa tabla, probarlo en el juego y contarlo en las notas, el README y la ficha. Las pruebas del navegador lo ejercitan todo encendido; `stages()` comprueba lo que ve quien instala la versión.

## Generar los mapas

En `tools/navegador`, con el juego instalado, tras `npm install` y por este orden. **Un solo proceso pesado a la vez** (pasan de 1 GB):

1. `node descargar.mjs`: geometría de los mapas.
2. `node suelo.mjs <texturas.csv> <AreaTable.jsonl> <resto> <divisor>`: caminos y zona de cada trozo de suelo.
3. `node mallar.mjs <mapa> <resto> <divisor>`: malla por casilla en `malla/`.
4. `node --max-old-space-size=1800 caidas.mjs <mapa> <resto> <divisor>`: bajadas sin daño, en `caidas/` (divisor 8 en los mapas 0 y 1; no mezclar divisores que cubran el mismo trozo).
5. `node empaquetar.mjs <mapa> ../../Maps/Trailwise_Map_<nombre>/Data.lua <AreaTable.jsonl>`.
6. `node enlaces.mjs ../../Data/Links.lua` y `python vuelos.py <wowdata/datos/db2> ../../Data/Taxi.lua`.

Áreas de polígono: 0 campo, 1 agua, 2 lava, 4 camino. El agua con fatiga no se malla. Tras un parche que cambie el terreno: borrar `raw/`, `suelo/`, `malla/` y `caidas/` y repetir.
