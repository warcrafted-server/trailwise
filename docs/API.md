# Usar Trailwise desde otro addon

Todo pasa por la global `Trailwise`. Posiciones como las de `UnitPosition`: norte, oeste, en yardas, y el mapa del mundo (0, 1, 2991, 2995).

| Llamada | Qué hace |
|---|---|
| `Trailwise:Follow(mapa, norte, oeste, { owner, title, detail, fn })` | Lleva hasta un punto. `owner` identifica a quién guía; `fn` se llama cuando cambia el camino |
| `Trailwise:Stop(owner)` | Deja de guiar, si guiaba ese dueño |
| `Trailwise:Between(mapa, n1, o1, n2, o2)` | Camino entre dos puntos, `{ points, yards }`, o nada mientras se calcula |
| `Trailwise:Survey(mapa, sitios, jugador, fn)` y `Trailwise:Cost(a, b)` | Lo que cuesta ir entre varios sitios, para ordenarlos |
| `Trailwise:Path()`, `:Next()`, `:Remaining()`, `:Version()` | Camino actual, siguiente giro, yardas que faltan y número que sube con cada cambio |
| `Trailwise:SetZone(contorno)`, `:SetTail(paradas)` | Zona de trabajo del destino y paradas siguientes, para el minimapa |
| `Trailwise:Configure(opciones)` | Impone las opciones que pase y deja disponible, también en su página, lo que aún no se ha estrenado (`Trailwise.LATER`). Para que salga en la página hay que llamarlo nada más cargarse Trailwise |
| `Trailwise:Release()` | Deja de imponer opciones: vuelven las del usuario |
| `Trailwise:PaintRoute(fn)` | Da otro aspecto a la barra de la ruta de misiones: `fn(marco)` la pinta y se repite en cada cambio |
| `Trailwise:OpenMenu(marco)`, `:MinimapButton()` | Abre el menú de Trailwise junto a un marco y da su botón del minimapa, para quien ponga su propio icono |

Sin TomTom instalado, la global `TomTom` ofrece además su interfaz habitual (`AddWaypoint`, `RemoveWaypoint`, `SetCrazyArrow`…).

## Uniframe

Todo lo de las misiones (la barra, la lista, los números del mapa, la flecha y el camino) es de Trailwise. Uniframe solo le presta el aspecto de sus barras, pone su icono en la suya y lleva dentro una copia (`Uniframe_Nav`) para quien no lo tenga suelto. La copia se actualiza con su `tools/sync_port.py trailwise <commit>`. **El original es este repositorio**: la copia no se edita.

- Solo Trailwise: funciona entero por su cuenta.
- Solo Uniframe: carga su copia, con la misma ventana, el mismo menú y su propia página de opciones.
- Los dos: Uniframe no carga su copia.

Con Uniframe está disponible también lo que Trailwise aún no ha estrenado (vuelos, peligro, enemigos…).
