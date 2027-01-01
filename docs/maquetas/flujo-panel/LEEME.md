# Maqueta completa del panel (Admin Express)

Un solo archivo, sin conexión ni datos reales: abre `proyecto/index.html`. Muestra cada pantalla en computadora y en teléfono.
Todos los nombres, montos, teléfonos y correos son inventados.

## Cómo se lee

- Las pantallas con etiqueta **«Como está hoy»** (grupos A a J) copian los textos, botones y ventanas del código actual de `lib/`.
- Los grupos **P y Q** («Propuesta») se diseñaron aquí primero; **ya están en el panel**.
- El grupo **R** («Propuesta») es el rediseño completo del panel. **Aprobado por el propietario** (2026-12-24); se pasó al panel por partes. **Los 12 módulos ya están en el panel (R1 a R32)** y no queda ninguno pendiente. La historia del proceso está en `docs/historico/REDISENO_PANEL_2026-12-24.md`.
- «Servicios activos en la zona» quita de la propuesta los servicios apagados. «Listas: Vacías» enseña los textos sin datos.
- El botón del administrador permite ver el panel como administrador, operador de zona o aliado.

- En la ficha del restaurante, «Buscar dirección» también acepta un Plus Code, coordenadas o un enlace largo de Google Maps: mueve el pin sin buscar y deja la dirección del local como está (`lib/core/admin_pasted_location.dart`).

## Pantallas y de dónde salen

| Grupo | Contenido | Código (`lib/`) |
|---|---|---|
| R | Rediseño: el panel completo | R1 a R4: `admin_shell.dart`, `admin_home.dart`. R5 a R10: `admin_drivers_board.dart`, `admin_people_board.dart`, `admin_detail_dialogs.dart`, `admin_driver_requests.dart`. R11 a R15: `admin_customers_board.dart`, `admin_alerts_*.dart`, `admin_support_*.dart`. R16 a R20: `admin_stores_*.dart`, `admin_pricing_*.dart`. R21 a R26: `admin_promos_*.dart`, `admin_sales_advisors.dart`, `admin_money_*.dart`, `admin_notices_*.dart`. R27 a R32: `admin_operator*.dart`, `admin_cities_*.dart`, `admin_reports_*.dart`, `admin_single_app_release.dart`, `admin_audit_sandbox.dart`, `admin_load_lab.dart` |
| P | «Pedidos y viajes», actualización de la app y zona predeterminada | `admin_services_*.dart` |
| Q | Configuración ordenada: cada ajuste en su módulo | `admin_config_pages.dart`, `admin_rules.dart`, `admin_panel.dart` |
| A, B | Entrada, Dashboard y Operaciones | `main.dart` y archivos `admin_*` de viajes, conductores, clientes y seguridad |
| C | Restaurantes y Delivery | `admin_marketplace*.dart`, `admin_delivery_*.dart` |
| D | Prioridad, Campeonato, Beneficios, Banners, Asesores | sus archivos `admin_*` |
| E | Pagos, Billeteras, Tarifas, Suscripciones, Deudas | `admin_distance_fares`, `admin_fare_rounding`, `admin_time_fares`, `admin_zone_cancellation_fees`, `admin_driver_quick_offers`, `admin_operator_fares`, `admin_operator_payments` y otros |
| F, G | Reportes, Auditoría, Soporte, Avisos, Tutoriales | sus archivos `admin_*` |
| H | Servicios, Zonas, Builds, Demanda, Operadores | `admin_zone_coverage_editor` y otros |
| I | Cuentas de prueba y Prueba de carga | sus archivos `admin_*` |
| J | Express Aliados | `partner_panel.dart` |

## Rediseño completo (R): aprobado y publicado en el panel

- El menú baja de 33 entradas a 18. R33 dice dónde quedó cada pantalla de antes.
- Todos los módulos usan el estilo de «Pedidos y viajes»: buscar, pestañas con número, filas y una ficha por persona, local o servicio.
- La ciudad y Producción/Prueba se eligen arriba, en un solo botón. En el teléfono hay barra inferior.
- R5 a R8 Conductores («¿Puede recibir pedidos?» dice qué le falta), R9 y R10 Solicitudes, R11 y R12 Clientes, R18 a R20 Servicios y precios.
- **R16, «Portada y categorías › General» (aprobada por el propietario y pasada al panel, 2026-12-24):** ordena, oculta y edita lo que sigue debajo del mapa en el inicio de la app. Se ve con Restaurante o Súper activo junto con Viajes o Envíos (propietario, 2026-12-28). Reemplaza los banners y carruseles de la portada antigua, que la app ya no abre. Los tipos de local (Restaurantes, Mercados…) están en «Ajustes».
- **Pestaña con la que se abre cada lista (propietario, 2026-12-24):** Conductores en «Por aprobar», Clientes en «Nuevos» y Locales en «Pendientes». «Todos» va siempre al final, para no traer a todos sin pedirlo. Al buscar se pasa sola a «Todos».
- R28 y R29: permisos por módulo (Nada, Ver, Todo) y lo que ve un operador.
- **«Restaurantes y Súper» para el operador (R28, 2026-12-31):** fila propia en la ficha. El operador ve y cambia solo lo de su ciudad; sin «Entrar a su panel», «Correo y contraseña», locales de demostración, tipos de local, textos generales ni interruptores (`lib/admin_store_access.dart`).
- **«Cupones y premios» y «Banners e inicio de la app» para el operador (R28, 2026-12-31):** dos filas propias. Solo su ciudad; sin reto de todas las ciudades, reglas de niveles, prioridad ni interruptores. Sin permiso de dinero, los códigos de regalo se ven tapados y un campeonato con premio solo se ve; el monto y el estado de pago de un banner piden su permiso. Sin «Restaurantes y Súper», Promociones suma la pestaña «Inicio» (`lib/admin_promo_access.dart`).
- **«Servicios», «Precios» y «Ciudades y aliados» para el operador (R28, 2026-12-31):** solo su ciudad y en Producción. «Servicios y precios»: sin «Nuevo servicio», nombre y vehículo, tarifas de respaldo, redondeo (solo verlo), demanda, lluvia, reglas de viajes ni interruptores. «Ciudades»: sin «Nueva ciudad», zonas de riesgo, países, formas de pago ni cobertura; en su ciudad solo cambia los servicios de la portada y la barra (Restaurante y Súper no). Comisión, límite de deuda y pagos extra por barrio se ven; cambiarlos pide además su permiso sensible. Aliados: sin abrir su panel ni sus usuarios; la comisión y los cortes piden su permiso. Con solo «Ver» no sale ningún botón de cambiar (`lib/admin_zone_access.dart`).
- **Lo que faltaba para el operador (R28, 2026-12-31):** filas «Despacho manual», «Viajes sospechosos», «Prioridad de conductores», «Demanda», «Reportes» y «Tutoriales», y las redes sociales en «Inicio y En vivo». Solo su ciudad y en Producción. Reportes: sin «En todas las ciudades» y «Exportar» pide permiso. Demanda y prioridad: solo mirar. Despacho: no asigna viajes con precio propuesto por el conductor. Sospechosos: «Inhabilitar» pide además «Suspender conductores». Tutoriales: sin el interruptor de obligatorios. Redes: solo su ciudad, el QR solo se mira.
- **R34 dice qué ya está en el panel** (los 12 módulos; Reportes ya tiene en el servidor los pedidos por día y los motivos) y qué se quitó.
- R5 a R10 ya son iguales a lo publicado: suspender o rechazar a un conductor confirma sin motivo, no hay «Local nuevo» (los comercios se crean en el panel) y las altas respondidas quedan en Conductores.
- **Pedir otra foto (propietario, 2026-12-24):** en toda foto aprobada (perfil, documentos y vehículo) «Pedir otra foto» pide el motivo y avisa que el conductor queda desconectado hasta que mande la nueva (si está en un viaje, lo termina primero). Con una pedida no sale «Libre» sino «Falta que mande una foto», y «¿Puede recibir pedidos?» lo marca en rojo. Las fotos del vehículo se ven con su estado (Por revisar, Aprobada, Rechazada), se actualizan, aprueban, rechazan, cargan o piden; los datos del vehículo no cambian. Tocar el aviso «Documento por revisar» abre la ficha en Documentos.
- La pestaña Documentos de la ficha (R7) es una simplificación: el panel conserva su visor de hoy, con cada foto, vista previa y datos leídos.

- **R35, R35b, R35c y R36, «Servicios y precios › Adicionales por barrio» (propietario, 2026-12-25; aplicado en el panel; la migración `20261231140000` todavía sin aplicar):** las zonas son barrios (polígonos) comunes a «Por horario» y «Por demanda». El panel solo tiene tema claro y el mapa también: barrios con borde azul y halo blanco, relleno azul translúcido más intenso cuanto más paga y monto en píldora azul con texto blanco. Se elige un horario y se toca un barrio para ponerle o quitarle el monto. «Barrios»: cambiar nombre, editar contorno o borrar (avisa si tiene monto en un horario). Cada barrio tiene además un interruptor (en la lista y junto a su título) que se aplica al momento, sin «Guardar»: apagado no paga por horario ni por demanda, pero conserva su monto y su dibujo; uno recién dibujado se puede apagar después de guardarlo. Vale para precio fijo y ofertados (solo precio fijo si el conductor elige cómo trabaja, R42); si coinciden horario y demanda, se paga solo el mayor. Topes, días y qué cuenta. R36: alguien más guardó antes.
  - **R35b dibujar y R35c corregir:** se tocan los bordes (un punto cerca de un barrio vecino se pega a él), se arrastra o toca un punto para moverlo, un punto chico añade otro, «Deshacer», «Quitar punto» y «Listo». De 3 a 400 puntos y sin lados cruzados.
  - El fondo es Mapbox streets-v12, como en el panel: dos capturas (`generador/fondo_mapbox*.webp`, la segunda es el detalle del centro al acercar) alineadas en Web Mercator con los barrios de prueba de Iquique, con el logo y «© Mapbox © OpenStreetMap».

- **R37 a R41, «Adicionales» solos (2026-12-25).** «Por demanda» (R37 a R39) está aplicado en el panel; «Lo aprendido» (R40 y R41) sigue siendo PROPUESTA sin aprobar y no se muestra en el panel.
  - **Por demanda** (R37; R38 «¿Por qué se encendió?»; R39 todo tranquilo): un barrio se enciende solo cuando piden al menos las personas distintas indicadas en los últimos minutos y hay menos conductores libres que pasajeros. Se ajustan radio, horario, monto mínimo y máximo, tiempo mínimo encendido, tope del día y máximo por conductor. Se guarda con «Guardar». El viaje ya tomado conserva su adicional.
  - **Fase 2, aprendizaje** (R40; R41 ciudad con pocos datos): compara cuántos viajes se tomaron con y sin adicional por día y hora, propone programas y, si se enciende «Programar solo lo que ya funcionó» (empieza apagado), los programa solo.
  - Todos los números son de ejemplo.

## R42 a R44, «Ofertado y precio fijo»: plan o comisión (2026-12-26, en el panel)

R42 es una subpestaña de «Servicios y precios»; R43, la lista de conductores de cada grupo; R44, el bloque «Cómo trabaja» de la ficha (solo lectura). Números de ejemplo.

- Con plan: el conductor elige ofertado, precio fijo o los dos, sin comisión. No necesita saldo.
- Sin plan: recibe todos los viajes, con comisión por viaje (cambio del 2027-01-01; 0 a 30 %, ejemplo 10 % del valor completo o del precio acordado). Puede quedar debiendo hasta «Cuánto puede deber» (Bs 5 o CLP 1400); al llegar deja de recibir viajes hasta recargar. No se corta un viaje en curso.
- Cupones y adicionales solo en viajes de precio fijo.
- R42: comisión, cuánto puede deber, envíos, planes, ejemplo sin plan (con la línea del caso con plan), «Deuda total» y los grupos: Sin plan; con plan Solo ofertado, Solo precio fijo y Los dos; En pausa por deuda (también cuenta en Sin plan).
- R43: el saldo negativo sale como «Debe Bs X» en rojo. R44: Recibe, Plan o «Sin plan · 10 %», Saldo o «Debe Bs X de Bs 5», comisiones del mes y en pausa.
- Interruptor por ciudad «El conductor elige cómo trabaja»: apagado en Producción y encendido en Prueba; en Producción pide confirmar. Apagado, todo sigue como hoy.
- **Adicionales por barrio:** con esta función encendida cuentan solo en precio fijo; apagada, en precio fijo y ofertados.
- Código: `lib/admin_pricing_modes.dart` (PR #410 y #411).

## R16b a R16f, «Cortes»: día, corte a mano y desglose (2026-12-26, en el panel desde el 2026-12-27)

En «Restaurantes y Súper › Cortes», para los dos países. Números de ejemplo.

- R16b «Día del corte»: tarjeta arriba («Todos los lunes · Próximo corte: lunes 28/12») y ventana de «Cambiar». Cambiar el día no hace un corte.
- R16c y R16d «Hacer corte ahora»: elegir locales y revisar antes de confirmar. Solo quien puede editar ve los botones.
- R16e: un corte cerrado con el desglose por pedido. R16f: Trinidad, «Semana en curso» abierta por local.
- R17 («Dinero») usa el día elegido. Las capturas son la vista «Las dos» a 1460 × 801.
- El desglose es privado de Express: los locales no lo ven.
- Código: `lib/admin_cut_controls.dart`. **Panel sin publicar.**

## Ventana «Pedido»: comisiones y liquidación (C7, C7b a C7d)

Se abre al tocar un pedido en «Pedidos» (C6) y desde su ficha con «Comisiones y liquidación» (P2, P5). En orden: estado y pago, «Cómo se repartió el dinero» (lo que pagó el cliente, quién lo cobró y partes que suman el total), «Quién le debe a quién» (solo saldos mayores que cero y qué pasa con cada uno), «Qué falta hacer» y «Conversación y comprobantes» (plegada con más de 4 mensajes). Marcar una deuda como pagada siempre pide confirmar (C7c); sin deudas, «Todo saldado» (C7d). Código: `admin_order_accounts.dart`.

## Fotos del envío y del pedido (ficha, P4 y P23)

La ficha de un envío (de empresa, pedido en la app o repartidor que pide un restaurante, P22) muestra «Al recoger» y «Al entregar», una al lado de la otra, con su hora; al tocarlas se abren en grande. Sin foto: el motivo del repartidor, «Todavía no» o «No se tomó». En un pedido de restaurante o súper con repartidor (P23) la sección se llama «Fotos del pedido», y no aparece sin repartidor ni en un pedido cerrado sin registro. No aparece en viajes ni fletes, ni en una solicitud de restaurante ya terminada y sin registro (de antes o con una app vieja). El administrador ve las dos; el local, solo la de entrega. Código: `admin_service_photos.dart`.

## La propuesta: un solo lugar para los cuatro servicios

Hasta la 1.1.0 (pantallas A a J), viajes, despacho manual, pedidos de restaurante y envíos directos estaban en cuatro lugares, y los envíos no se podían abrir.
«Pedidos y viajes» los junta en una lista; las mismas acciones para todos:

- **Asignar a mano**, **Reasignar**, **Liberar** (vuelve a buscar sin cancelar) y **Cancelar** con motivo.
- Al cancelar algo ya pagado pregunta si se reembolsa. «Sin reembolso» deja «Reembolsar ahora» para después. En efectivo no pregunta.
- «Por atender» junta lo que necesita a una persona: sin repartidor, local que no responde, comprobante, reembolso con problema.
- P14 enseña, acción por acción, qué se puede hacer en cada servicio.
- Un servicio apagado no se nombra, pero **sus pedidos abiertos deben seguir visibles hasta terminar**: al montarlo, no filtrarlos solo por servicio activo.

### Ya está en el panel (1.1.1)

La propuesta P está construida: lista, ficha, acciones, Dashboard, mapa en vivo y menú.
Servidor en Expressdelivery: migraciones `20261225150000` a `20261225154000` y función `admin-order-refund`. Cada acción tiene su permiso, motivo e historial, y respeta zona y Prueba/Producción.

P20 es la actualización dentro de la app Android (1.1.2): ventana, franja sobre el panel y «Buscar actualización» en el menú del teléfono.

P21 es la zona predeterminada: en los filtros, «Fijar …» deja la zona con la que abre el panel. Se guarda en la cuenta y vale en la web y en el teléfono. El operador de una sola zona no la ve.

### Configuración ordenada (Q): ya está en el panel

El propietario la aprobó el 24/12/2026, sin la lista de accesos «¿Dónde está cada ajuste?».
Cada ajuste está en su módulo y se quitó lo que la app no lee: Taxi/Delivery globales, pagos globales, comisión y radio, zona horaria y soporte, SMS, AdMob, SOS/chat/llamadas/lugares globales y versión mínima. No se borró nada en la base de datos.
Los interruptores conservan sus claves y su alcance (`feature_switch_scopes`). En Producción cambian solo la ciudad elegida; en Prueba, todas las cuentas de Prueba.
Los números de «Reglas de viajes» y el mantenimiento valen para todas las ciudades y para Prueba. Antes, con «Prueba» arriba, se guardaban en una copia que nadie lee.

### Reglas decididas por el propietario (P15)

1. Se puede reasignar después del retiro, con advertencia.
2. Si se cancela en efectivo y el repartidor ya pagó al local, el local siempre le devuelve el dinero.
3. Solo el administrador principal reembolsa; si cancela un operador, el reembolso queda pendiente.
4. Liberar mantiene el mismo viaje; no se le dice al pasajero que se canceló.

**«En vivo» (2026-12-26):** sin un viaje enfocado, el mapa dibuja la zona de la ciudad elegida tal como está en «Ciudades» (polígono o radio).

**«Cambiar correo» (ficha del conductor, B19):** si el correo lo ocupa una cuenta vacía, al confirmar sale el aviso en la misma ventana y el botón pasa a «Borrar cuenta vacía y cambiar correo»; con actividad no se puede usar. Datos de ejemplo.

**Formas de pedir un viaje:** interruptor en «Reglas de viajes» (R18). Un viaje puede no tener precio («Sin precio todavía»; al asignarlo a mano hay que escribir la tarifa, P6b) o no tener destino ni precio («Sin destino», «Precio acordado entre ellos», sin forma de pago ni PIN, P3b). Datos de ejemplo.

**«Mapa del viaje» (P24 a P27, 2026-12-28):** en viajes, envíos y pedidos terminados o cancelados (`lib/admin_service_track.dart`, función `admin_service_track_v1`). Recogida, destino, ruta calculada, recorrido real del conductor y dónde canceló o terminó. Si el último punto es viejo dice «Última ubicación». Si canceló otra persona dice «Aquí estaba al cancelarse». El recorrido y el teléfono del pasajero al pedir se guardan 90 días; este último, desde el 2026-12-28. Datos de ejemplo.

**Redes sociales por ciudad (Q12, 2026-12-29):** pestañas de la ciudad elegida, todo el país y General; cada campo vacío dice qué enlace se ve y «No mostrar» oculta el botón ahí. Enlaces de ejemplo. Falta rehacer la captura `Q12.webp`.

**«Suspendidos por cancelar» (R11b, 2026-12-30):** pestaña de «Clientes» (`lib/admin_wait_suspensions.dart`) y, en «Reglas de viajes» (R18), el interruptor «Aviso de conductor lejos». Datos de ejemplo. Falta la captura `R11b.webp`.

**Envíos en «Servicios y precios» (R18, 2026-12-30):** «Envíos» y cada vehículo (moto, auto, carga) se ponen «Activo» o «Apagado» desde la lista o «Quién lo ve»; queda siempre un vehículo encendido y el conteo no suma los vehículos aparte. La fila «Delivery» no se muestra. Un servicio cuyo módulo no está en el inicio de la app sale «Apagado», y al activarlo vuelve al inicio. Falta rehacer las capturas `R18.webp` y `R19.webp`.

## Cambiar la maqueta

Se edita en `generador/`, nunca en `proyecto/index.html`:

- `rediseno_a.js` y `rediseno_b.js` (R), `propuesta.js` (P), `config.js` (Q), `hoy_a.js` (A y B), `hoy_b.js` (C y D), `hoy_c.js` (E a J), `interruptores.js` (lista de funciones), `datos.js`, `piezas.js`, `marco.js`, `estilos.css`.
- `capturas/`: una imagen por código, con computadora y teléfono. Se rehacen al cambiar la maqueta.
- `python3 -I armar.py` genera la página. Si se usa un icono nuevo: `python3 iconos.py <carpeta de Flutter>` antes (necesita `fonttools` y `brotli`).
