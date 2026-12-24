# Comprobaciones manuales en juego

Una sección por versión. El resultado se anota también en la columna «Probada» de `PUBLICACIONES.md`.

## 0.1.0

Pendiente. Con la copia pública (`python tools/enlazar.py publico`), sin Uniframe ni TomTom:

- [ ] Carga sin errores y `/trailwise` abre las opciones, solo con flecha y mapas.
- [ ] `/way 50 50 prueba`: sale la flecha con destino y distancia, y el camino en el mapa y el minimapa.
- [ ] Alt+clic en el mapa marca un punto; clic derecho lo quita. Los puntos siguen tras `/reload`.
- [ ] Al desviarte, el camino se rehace desde donde estás.
- [ ] Un punto de Questie llega a Trailwise.
- [ ] Con TomTom activado, `/way` sigue siendo de TomTom y no hay errores.

Con Uniframe:

- [ ] Trailwise y Uniframe activos: una sola flecha y un solo camino, y la ruta de misiones funciona.
- [ ] Solo Uniframe: todo sigue como antes.
