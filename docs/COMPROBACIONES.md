# Comprobaciones manuales en juego

Una sección por versión. El resultado se anota también en la columna «Probada» de `PUBLICACIONES.md`.

## 0.1.0

Probada por el usuario el 2026-12-25. Con la copia pública (`python tools/enlazar.py publico`), sin Uniframe ni TomTom:

- [x] Carga sin errores y `/trailwise` abre las opciones, solo con flecha y mapas.
- [x] `/way 50 50 prueba`: sale la flecha con destino y distancia, y el camino en el mapa y el minimapa.
- [x] Alt+clic en el mapa marca un punto; clic derecho lo quita. Los puntos siguen tras `/reload`.
- [x] Al desviarte, el camino se rehace desde donde estás.
- [x] Un punto de Questie llega a Trailwise.
- [x] Con TomTom activado y sin Uniframe, `/way` es de TomTom y la flecha de Trailwise lleva al mismo punto por el terreno.

Con Uniframe:

- [x] Trailwise y Uniframe activos: una sola flecha y un solo camino, y la ruta de misiones funciona.
- [x] Solo Uniframe: todo sigue como antes.

## 0.1.1

- [x] En Ventormenta el camino va por las calles hasta Mathias Shaw (visto por el usuario desde Uniframe el 2026-12-25).
- Copia pública sin Uniframe: no probada en el juego, por decisión del usuario; el trayecto se simuló con las opciones del addon suelto.

## 0.2.0

- [ ] El camino sale redondeado y con borde en el mapa del mundo y en el minimapa.
- [ ] Los puntos llevan la marca del juego: dorada la actual, de bronce las demás; se iluminan con el ratón encima.
- [ ] Bajo la flecha salen la distancia y el tiempo, y el tiempo cambia al ir montado.
- [ ] Al llegar a un punto sale «Has llegado» y la flecha se desvanece sola; al marcar otro, vuelve.
- [ ] El fondo de los textos se ve suave, sin un recuadro.

- [ ] El botón del minimapa se ve bien, se arrastra y con un clic abre el menú: compartir, quitar puntos (solo si los hay), guía y opciones. Se oculta desde las opciones.
- [ ] En ese menú o en las opciones, la guía abre la ventana con el logotipo de Campfire Addons y la dirección marcada; Ctrl+C la copia y Esc la cierra.

Compartir (vale con Uniframe activo o sin él):

- [ ] Al aceptar, avanzar y entregar misiones que falten, `/trailwise compartir` enseña cuántos sitios hay.
- [ ] Ctrl+C en la ventana copia el enlace entero y da las gracias; al volver a abrirla no hay nada nuevo.
- [ ] El aviso sale en una posada o ciudad, se cierra con un clic y no vuelve en 5 días; «No volver a avisar» se respeta.
- [ ] Al entrar en combate, la ventana se cierra sola.

## 0.3.0

Copia pública, con los demás addons desactivados (tampoco Questie ni Uniframe), vista por el usuario el 2026-12-27 en Páramos de Poniente:

- [x] La barra lleva la primera parada, con su distancia y los botones.
- [x] La flecha señala con objetivo, distancia y tiempo.
- [x] La lista enseña las paradas y lo que queda fuera, con su motivo.
- [x] El mapa enseña los números y el camino, con el tramo siguiente destacado.
- [x] En la lista de addons, los cuatro mapas salen dentro de Trailwise y el título se pliega.
- [x] El camino sale en Reinos del Este con las carpetas de mapas nuevas.
- [ ] Lo mismo en Kalimdor.
- [x] La ventana, la barra y el botón del mapa dicen «Trailwise - Ruta de misiones».

## 0.4.0

- [ ] Botón del minimapa → «Diario del explorador»: medallas, insignia y pestañas Zonas y Compartir, sin huecos ni textos cortados.
- [ ] Al coger una hierba o una veta, abrir un cofre, hablar con un vendedor o un instructor y aceptar una misión, sube la cuenta del diario.
- [ ] «Compartir lo descubierto»: Ctrl+C, pegar en el navegador, Enviar, y el código que da la web sella las medallas.
- [ ] Lo que Trailwise ya tenía apuntado sigue ahí.
- [ ] Opciones: las dos casillas del diario y el botón «Abrir el diario».
- [ ] Minimapa: un solo camino hasta la parada; al llegar a ella, el camino a la siguiente.

## Previsto para 0.5.0 y 0.8.0

Visto por el usuario desde Uniframe el 2026-12-25, con un druida de nivel 15:

- [x] La ruta a Claro de la Luna propone el hechizo de teletransporte en vez de ir a pie por Frondavil (0.5.0).
- [x] Para volver propone el vuelo (0.5.0).
- [x] Desde donde deja el hechizo, la flecha lleva a la misión; se queda a unos 10-15 m porque el personaje está en la planta de arriba de un edificio (0.5.0).
- [x] Tras entregar, la flecha lleva al maestro de vuelo y este ofrece el vuelo a Aldea Rut'theran (0.5.0). Sin ver con la Horda, a Cima del Trueno.
- [ ] Aviso de peligro cuando no hay otro paso que una zona mortal (0.8.0).
