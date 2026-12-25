# Comprobaciones manuales en juego

Una sección por versión. El resultado se anota también en la columna «Probada» de `PUBLICACIONES.md`.

## 0.1.0

Probada por el usuario el 2026-12-25 (falta lo que está sin marcar). Con la copia pública (`python tools/enlazar.py publico`), sin Uniframe ni TomTom:

- [x] Carga sin errores y `/trailwise` abre las opciones, solo con flecha y mapas.
- [x] `/way 50 50 prueba`: sale la flecha con destino y distancia, y el camino en el mapa y el minimapa.
- [x] Alt+clic en el mapa marca un punto; clic derecho lo quita. Los puntos siguen tras `/reload`.
- [x] Al desviarte, el camino se rehace desde donde estás.
- [ ] Un punto de Questie llega a Trailwise.
- [ ] Con TomTom activado y sin Uniframe, `/way` es de TomTom y la flecha de Trailwise lleva al mismo punto por el terreno.

Con Uniframe:

- [x] Trailwise y Uniframe activos: una sola flecha y un solo camino, y la ruta de misiones funciona.
- [x] Solo Uniframe: todo sigue como antes.
