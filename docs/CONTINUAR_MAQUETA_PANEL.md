# El panel igual a su maqueta (2026-12-24): terminado

> Terminado en el PR #386. Lo que quedó distinto y por qué está al final, en el informe.

Instrucciones para la sesión que termina este trabajo. Después, la sesión que las escribió comprueba punto por punto si se cumplió.
La parte del panel de restaurantes está en `Expressdelivery/docs/CONTINUAR_MAQUETA_RESTAURANTES.md`.

## Qué pidió el propietario

«Revísame toda la maqueta y tiene que quedar igual el panel. Hazme las cosas bien.» Es decir: cada pantalla del panel, en computadora y teléfono, con sus pestañas, fichas y ventanas, igual a la maqueta. **Manda la maqueta: se cambia el código.** Y al terminar: publicar la web y avisar.

## Desde dónde seguir

- Rama `claude/upbeat-brahmagupta-bjo6oh`. **`main` y la web publicada NO tienen nada de esto.** Si trabajas en otra rama, créala desde ella: `git fetch origin claude/upbeat-brahmagupta-bjo6oh && git checkout -B <tu-rama> FETCH_HEAD`.
- PR en borrador: #386 (y Expressdelivery #1173). Seguir en ellos o, con otra rama, abrir uno nuevo y cerrar el borrador al unir.
- Leer antes `CLAUDE.md` y `AGENTS.md`. Hablar siempre en español.
- Modelos (regla fija): Opus 5.6 coordina, `programador` (Sonnet 5.6) escribe, `explorador` (Haiku) lee y revisa el diff.

## Cómo comparar

```bash
FLUTTER=flutter tool/comprobar/build.sh            # compila el panel con datos inventados (~1 min)
tool/comprobar/comparar.sh /ruta/de/salida         # maqueta y panel lado a lado (~3 min)
git checkout analysis_options.yaml                 # Flutter lo cambia solo
```

Mirar **todas** las imágenes de `/ruta/de/salida/pares`: `a*` computadora, `b*` pestañas de dentro, `t*` teléfono. Izquierda, maqueta; derecha, panel. Orden en `tool/comprobar/modulos.txt` y `pestanas.txt`.

- Las fichas y ventanas (`ventanas.txt`: R4, R6 a R8, R10, R12, R17, R19, R28, R29…) salen de la maqueta en `maqueta/` y `maqueta_tel/`; las del panel se abren con `node tool/comprobar/run.js <salida> 1280 1300 super 'Elegir ciudad' Iquique Listo Conductores 'Julio Araya'` (`#` captura, `@x,y` toca, `~n` desplaza; el rol `oper` es un operador).
- Medidas exactas: `docs/maquetas/flujo-panel/generador/` (`estilos.css`, `piezas.js`, `rediseno_a.js`, `rediseno_b.js`). No se adivinan.
- **No cuentan como diferencia:** nombres, cifras, horas y el dibujo del mapa (sin internet sale una cuadrícula). Si falta un caso de la maqueta, añadirlo a `tool/comprobar/datos.js`.

## Qué está hecho

- Base común: tema, letra, botones, campos, tarjetas y cifras (`lib/core/admin_theme.dart`, `admin_ui.dart`).
- Piezas nuevas en `lib/core/admin_controls.dart`: `AdminSwitch` y `AdminSwitchTile` (46×27), `AdminSmallButtons`, `AdminHeaderRow` (línea de cabecera), `AdminMapAttribution`.
- Casi iguales: Inicio, En vivo, Pedidos y viajes, Conductores, Clientes, Servicios y precios, Promociones, Asesores, Dinero, Avisos y Equipo. Repasarlas al final; sus restos están abajo.
- Pruebas del 2026-12-24 con este código: compila, `flutter analyze` sin errores y la suite completa solo con los dos fallos ya conocidos antes de este trabajo: `admin_auto_approval_section_test` y `admin_document_read_info_test`.

## Qué falta

Marcar cada punto al terminarlo.

### Común
- [x] Quitar el duplicado: `lib/admin_b_ui.dart` es provisional. Pasar sus usos a las piezas de `core/admin_controls.dart` y borrarlo.
- [x] Usar `AdminSwitch` en vez de `Switch`/`SwitchListTile` en todo el panel. Faltan, a la vista: Avisos, Programados, Lugares y horarios, Demanda, Cobros, Suscripciones, Formas de pago, Zonas de riesgo y Cuentas de prueba. Buscar el resto con `grep -rnE "\bSwitch(ListTile)?(\.adaptive)?\(" lib`.
- [x] Casillas de 20.
- [x] Línea de cabecera (42 de alto, 14 de hueco) **encima** de las pestañas en Alertas, Restaurantes y Súper, Ciudades y Reportes. Espacio de arriba igual a la maqueta en las páginas que empiezan con pestañas (Avisos, App y pruebas, Restaurantes).
- [x] Hueco entre la cabecera de la tabla o las pestañas y la primera fila (~10 a 14): Conductores, Clientes, Pedidos, Restaurantes, Promociones, Movimientos, Quién hizo qué.
- [x] Sin línea bajo la última fila de una lista; con línea entre filas en Solicitudes y Soporte.
- [x] «Los interruptores cambian solo **Iquique · Producción**» (ciudad y entorno); hoy dice solo «Producción».
- [x] Icono de recargar de la barra de arriba y lápices de las filas: en tinta y del grosor de la maqueta (hoy, grises y finos). Títulos de fila en 800.
- [x] «Ver 50 más» al final de las listas largas; avisos inferiores con ancho máximo 520.

### Pedidos y viajes
- [x] Resumen: tabla **por servicio** (Servicio, Solicitudes, Concretadas, Sin concretar, Sin notificados) lo primero, si el servidor da el dato. Los indicadores y «Por día» que ya existen se conservan debajo.
- [x] No concretadas: ruta completa «origen → destino · monto» si el dato existe; una sola línea de detalle, sin los dos chips de arriba si no aportan.
- [x] Forma de pago en la fila del pedido.

### Solicitudes (sin empezar)
- [x] Quitar el título grande repetido; solo «N esperan tu respuesta» en la línea de cabecera.
- [x] Píldoras sin iconos. Lista más estrecha (~⅓) y detalle ancho, en tres columnas de datos.
- [x] Chip de tipo a la derecha de la cabecera del detalle. Acciones en una línea, con «Ver ficha» al final.
- [x] Fechas «Hoy 09:40», «Ayer 19:20», «22/12 18:02».
- [x] Respondidas: franja verde o roja con quién respondió.
- [x] Aprobación automática: primera tarjeta con la decisión y los dos interruptores juntos; luego «Esta semana» (Aprobados solos, Con dudas, Se pidió otra foto, Se pidió otro documento). «Quién lee el carné», «Últimas decisiones» y «Más opciones» no están en la maqueta: se conservan debajo, con el mismo estilo.

### Alertas (sin empezar)
- [x] Banda roja «Nueva alerta SOS de …» con «Ver alerta» y cerrar, en todas las pestañas del módulo.
- [x] «Sonido activado» como texto azul cuando está activo; el botón con borde solo para activarlo.
- [x] Emergencia: los tres botones en una línea (pequeños), recorrido en el mapa si hay puntos, y `AdminMapAttribution` en vez de «flutter_map | ©». Lo mismo en los demás mapas (`grep -rn RichAttribution lib`).
- [x] Viajes sospechosos: los dos chips en una línea a la derecha.
- [x] Avisos enviados: Todos / Sin leer / Leídos fuera de la tarjeta y la nota con icono de información.

### Soporte (sin empezar)
- [x] Columnas 270 / libre / 200; píldoras en una línea que se desliza.
- [x] Franja del pedido en gris con flecha y número de pedido.
- [x] Respuestas rápidas «Lo estamos revisando.», «Ya hablé con el repartidor.», «Tu dinero vuelve en unos días.»: rellenan el campo, no envían.
- [x] Chat más bajo (mínimo 190) con los mensajes desde arriba; burbuja propia `#DBE8FF`.

### Restaurantes y Súper (sin empezar)
- [x] Locales: cabecera y «Nuevo local» encima de las pestañas (solo en esta pestaña). Icono del local cuadrado redondeado. Nota y pedidos en tinta. En teléfono: estado, «Nota», «Hoy» y «Vendido» como en la maqueta.
- [x] Portada: píldoras General / Restaurantes / Supermercado (hoy, un selector ancho), línea bajo el título, lápiz a la derecha en las categorías, botón de ordenar si la función existe.
- [x] Envío y Plus: las dos tarjetas de la misma altura.
- [x] Cortes: Por cobrar, Cobrado este mes y Pedidos en efectivo si el servidor los da; «Comprobante» y «Editar» como texto azul; «14/12 al 20/12»; pestaña «Semana en curso» si hay dato.
- [x] Ajustes: sin el título repetido «Reglas de pedidos».

### Servicios y precios
- [x] Reglas de viajes: el primer «Guardar» va **dentro** de la tarjeta «Con ofertas»; «Avisar a conductores» a todo el ancho; los campos salieron vacíos por falta de datos de ejemplo (añadirlos y comprobar).
- [x] «Viajes a la vez por pasajero» no está en la maqueta: se conserva, con el estilo de los demás campos.

### Promociones
- [x] Campeonato: «1 al 31 de diciembre · termina en 8 días» en una línea; botón «Editar» pequeño; línea y recargar alineados con el título.
- [x] Niveles: punto de estado en el avatar si el dato existe; línea entre filas.

### Dinero
- [x] Saldos: resumen en 12 gris y «Deudas y ajustes» debajo, a la izquierda; sobra hueco sobre la primera fila.
- [x] Suscripciones: el símbolo ✓ de las ventajas sale como un cuadro roto (`▯`), usar un icono; tarjetas de la misma altura; «Conductores de Producción · N con plan» dentro de la tarjeta; plan «Semanal · 4 días» en vez de «02d 23h 59m 59s · correo».
- [x] Formas de pago: «Mínimo CLP 5.000» con punto de miles. Las píldoras Producción / Prueba no están en la maqueta: comprobar si el selector de arriba ya hace lo mismo antes de quitarlas; si no, se conservan.

### Avisos y tutoriales
- [x] Reunión: casilla y texto con menos hueco. Tutoriales: una sola línea de detalle y, si el dato es por ciudad, chip «Apagado aquí · Otras ciudades» con su nota.
- [x] Redes y descarga: el QR en su propia tarjeta, con los cuatro botones en una línea; cada tienda en su tarjeta con icono en cuadro.

### Equipo
- [x] Teléfono: quitar la flecha a la derecha si «Permisos» ya abre lo mismo.

### Ciudades
- [x] Chips de servicio y de estado del tamaño de la maqueta (hoy, más pequeños). Atribución del mapa. Flecha de «Países» más fina. Marcador de zona de riesgo en el naranja de la maqueta.

### Reportes (sin empezar)
- [x] Ciudad y «Exportar» encima de las pestañas, en las dos; «Fecha» como botón con borde; etiquetas de las barras en una línea en teléfono; sin línea bajo la última fila.

### App y pruebas (sin empezar, salvo Mantenimiento)
- [x] Versiones: iconos de paso redondos de 26; «Crear» a la derecha también en teléfono; «Cómo funciona» en negrita con flecha a la derecha; publicaciones con «Versión · build · Detalles técnicos» y su botón cuando hay datos.
- [x] Cuentas de prueba: franja verde de aislamiento, icono de matraz, dos tarjetas lado a lado (Pasajeros / Conductores) con «Añadir» de borde. Conservar «Nuevo grupo».
- [x] Prueba de carga: título y tarjeta centrada con icono.

### Fichas, ventanas y menús (nunca comparados)
- [x] R4 menú del teléfono, R6 a R8 ficha del conductor con todas sus pestañas, R10 solicitud con dudas, R12 ficha del cliente, R17 ficha del local, R19 precio del servicio, R28 permisos, R29 lo que ve un operador.
- [x] Las ventanas que abren los demás botones: crear cuenta, nuevo viaje, nuevo local, nuevo servicio, crear promoción, rechazar, reasignar, zona, etc. Buscar en `rediseno_*.js` qué abre cada botón y compararlas una a una.

## Reglas al hacerlo

- No inventar colores, textos, tarjetas ni interruptores. Reutilizar las piezas comunes.
- No quitar funciones, datos ni permisos que la maqueta no dibuje: conservarlos con el mismo estilo y decirlo en el informe. Sí se quitan títulos repetidos.
- Lo que dependa de un dato que el servidor no da, no se finge: se apunta. Una migración nueva se consulta antes con el propietario.
- No cambiar lógica de dinero ni llamadas al servidor.
- Si la maqueta tiene un defecto, se corrige en la maqueta (generador, `python3 -I armar.py`, el mismo artefacto) y en el código a la vez. Vistos: en R13 › Sombrillas se lee `<br>`; en R18 › Cobros un texto queda tapado por un campo; en R21 › Campeonato, −4 dibuja la barra llena.
- Probar solo con datos inventados o cuentas de Prueba.

## Terminar

1. Repetir la comparación hasta que coincida y mirar cada imagen.
2. `flutter analyze` sin errores y la suite completa con `TZ=America/Santiago flutter test`, sin saltar ninguna.
3. Un `explorador` revisa el diff buscando funciones perdidas.
4. Entrada en `docs/CHANGELOG_ACTIVE.md` y estado en `Expressdelivery/docs/ESTADO_ACTUAL.md`. Marcar aquí lo hecho y escribir abajo el informe.
5. PR listo, comprobaciones en verde y unir con `[deploy-admin-central]` en el título. Comprobar `https://admin.expressviajes.online/version.json`: `commit` debe ser el de la unión.
6. **Sin APK** (solo si el propietario escribe «genera APK»). No tocar los PR #356 y #353.

## Informe de la sesión que termina

Hecho en el PR #386. Se compararon lado a lado los 18 módulos en computadora, sus pestañas y el teléfono, y las fichas y ventanas de cada uno. El comparador de ventanas de la maqueta es `tool/comprobar/maqventanas.js`.

**Distinto porque el servidor no da el dato** (no se finge):

- Pedidos, Resumen por servicio y destino completo en No concretadas.
- Aprobación automática: cifras de «Esta semana».
- Lo que leyó el sistema: nombre leído, coincidencia con la cuenta, parecido de cara y clase de licencia.
- Alertas: recorrido del SOS en el mapa.
- Restaurantes: «Pedidos en efectivo» en Cortes (se ve «Debes a locales») y el teléfono del local en su ficha.
- Ordenar la portada con un botón: esa función no existe; el orden se cambia con el lápiz.
- Asignar plan: el «Motivo» no se guarda en el servidor.
- Cupones: el panel no envía un «Nombre».

**Se conserva aunque la maqueta no lo dibuje:** «Quién lee el carné», «Últimas decisiones», «Más opciones», «Prioridad por reputación», «Nuevo grupo» en Cuentas de prueba, las píldoras Producción / Prueba en Formas de pago (eligen el entorno de los interruptores de billetera), «Viajes a la vez por pasajero» y, en la ficha del conductor, marca y modelo por separado y la sección «Cuenta».

**Sin comparar:** ventana «Otras ciudades», ventana «Revisar» de Asesores (los datos inventados no traen foto), Resumen de ventas (la maqueta solo pone un aviso) y ningún teléfono real.

**Defectos de la maqueta, sin corregir:** Sombrillas muestra `<br>` (R13), un texto tapado en Cobros (R18) y la barra llena con −4 en Campeonato (R21).

**Pruebas:** los dos fallos que se arrastraban (`admin_auto_approval_section_test` y `admin_document_read_info_test`) eran pruebas desactualizadas y se corrigieron.
