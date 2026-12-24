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
| `Trailwise:Configure(opciones, compartido)` | Con `compartido`, solo impone las opciones que pase; sin él, el otro addon se encarga de todas y Trailwise no crea su página. En los dos casos queda disponible lo que aún no se ha estrenado (`Trailwise.LATER`) |
| `Trailwise:Release()` | Deja de imponer opciones: vuelven las del usuario |

Sin TomTom instalado, la global `TomTom` ofrece además su interfaz habitual (`AddWaypoint`, `RemoveWaypoint`, `SetCrazyArrow`…).

## Uniframe

Uniframe incluye una copia de este código (`Uniframe_Nav`), que se actualiza con su `tools/sync_port.py trailwise <commit>`. **El original es este repositorio**: la copia no se edita.

- Solo Trailwise: funciona entero por su cuenta.
- Solo Uniframe: usa su copia, integrada, con todas las funciones y las opciones de la ruta de misiones.
- Los dos: Uniframe no carga su copia y usa Trailwise, que conserva sus opciones y sus puntos. Lo que Trailwise aún no ha estrenado (vuelos, peligro, enemigos…) sigue funcionando con las opciones de Uniframe, y pasa a las de Trailwise cuando se estrena.
