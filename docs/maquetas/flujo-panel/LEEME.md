# Maqueta completa del panel (Admin Express)

Un solo archivo, sin conexión ni datos reales: abre `proyecto/index.html`. Muestra cada pantalla en computadora y en teléfono.
Todos los nombres, montos, teléfonos y correos son inventados.

## Cómo se lee

- Las pantallas con etiqueta **«Como está hoy»** (grupos A a J) copian los textos, botones y ventanas del código actual de `lib/`.
- Los grupos **P y Q** («Propuesta») se diseñaron aquí primero; **ya están en el panel**.
- El grupo **R** («Propuesta») es el rediseño completo del panel. **Aprobado por el propietario** (2026-12-24); se pasó al panel por partes. **Los 12 módulos ya están en el panel (R1 a R32)** y no queda ninguno pendiente. La historia del proceso está en `docs/historico/REDISENO_PANEL_2026-12-24.md`.
- «Servicios activos en la zona» quita de la propuesta los servicios apagados. «Listas: Vacías» enseña los textos sin datos.
- El botón del administrador permite ver el panel como administrador, operador de zona o aliado.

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
- **R16, «Portada y categorías › General» (aprobada por el propietario y pasada al panel, 2026-12-24):** ordena, oculta y edita lo que sigue debajo del mapa en el inicio de la app. Solo se ve con los 4 servicios activos. Reemplaza los banners y carruseles de la portada antigua, que la app ya no abre. Los tipos de local (Restaurantes, Mercados…) están en «Ajustes».
- **Pestaña con la que se abre cada lista (propietario, 2026-12-24):** Conductores en «Por aprobar», Clientes en «Nuevos» y Locales en «Pendientes». «Todos» va siempre al final, para no traer a todos sin pedirlo. Al buscar se pasa sola a «Todos».
- R28 y R29: permisos por módulo (Nada, Ver, Todo) y lo que ve un operador.
- **R34 dice qué ya está en el panel** (los 12 módulos; Reportes ya tiene en el servidor los pedidos por día y los motivos) y qué se quitó.
- R5 a R10 ya son iguales a lo publicado: suspender o rechazar a un conductor confirma sin motivo, no hay «Local nuevo» (los comercios se crean en el panel) y las altas respondidas quedan en Conductores.
- **Pedir otra foto (propietario, 2026-12-24):** en toda foto aprobada (perfil, documentos y vehículo) «Pedir otra foto» pide el motivo y avisa que el conductor queda desconectado hasta que mande la nueva (si está en un viaje, lo termina primero). Con una pedida no sale «Libre» sino «Falta que mande una foto», y «¿Puede recibir pedidos?» lo marca en rojo. Las fotos del vehículo se ven con su estado (Por revisar, Aprobada, Rechazada), se actualizan, aprueban, rechazan, cargan o piden; los datos del vehículo no cambian. Tocar el aviso «Documento por revisar» abre la ficha en Documentos.
- La pestaña Documentos de la ficha (R7) es una simplificación: el panel conserva su visor de hoy, con cada foto, vista previa y datos leídos.

- **R35, «Servicios y precios › Adicionales» (2026-12-24; APROBADA por el propietario y aplicada en el panel; el aspecto de zonas cambió en la maqueta el 2026-12-25):** monto extra por zona y horario. Vale para precio fijo y ofertados (propietario, 2026-12-25); el adicional se suma aparte: no cambia la oferta ni lo que paga el pasajero. **La app y la base todavía pagan solo precio fijo hasta que se programe.** Con tope por día y máximo por conductor. Lo paga Express y va a la billetera del conductor sin poder retirarse. Lo que ve el conductor es la pantalla 12 de la maqueta del conductor. Un solo «Guardar» bajo el mapa (oculto al dibujar o editar), con «Tienes cambios sin guardar». El horario elegido se edita o borra desde los tres puntos; el lápiz cambia el nombre de la zona; «Otro monto» admite otro valor. Los horarios no cruzan la medianoche. El editor se ve aunque esté apagado. R36 muestra el aviso y «Recargar» cuando alguien más guardó antes.
  - **Zonas como polígonos con panal** (propietario, 2026-12-25; referencia: mapa de zonas de Yango). Zonas grandes pegadas, de lados rectos que siguen calles y la costa, con borde fino y relleno azul según el monto. De lejos solo los polígonos; al acercar aparece dentro un panal pequeño de líneas blancas recortado por el borde (cada celda entre unos 10 y 22 px; al pasar de ahí se funde con uno de la mitad). El tamaño de cada zona se dice en km².
  - **Dibujar:** se tocan las esquinas (se pegan a las que ya hay cerca), «Deshacer punto» y «Listo»; queda ese polígono exacto. No se admite una zona montada sobre otra. **Editar:** se arrastra una esquina, se toca o arrastra un punto chico para añadir otra, o se toca una esquina y «Quitar esquina»; «Deshacer» vuelve atrás. Las esquinas compartidas con la zona vecina se mueven juntas.
  - **El mapa se acerca y se aleja de verdad:** pellizco, rueda o trackpad y botones «+», «−» y «vista completa» (también con teclado); se arrastra con un dedo o el ratón, y arrastrar nunca pone puntos. Se conserva al cambiar de horario.
  - **Falta en la app y en el panel:** todavía usan cuadritos de 50 m como borde de la zona y para decidir el pago. Pasarlos a polígono está pendiente hasta que el propietario vea la maqueta.

- **R37 a R41, «Adicionales» solos (2026-12-25; PROPUESTA sin aprobar, solo en la maqueta: no está en el panel, la app ni la base).** En la pestaña Adicionales hay tres vistas: «Por horario» (lo de R35), «Por demanda» y «Lo aprendido».
  - **Fase 1, por demanda** (R37; R38 «¿Por qué se encendió?»; R39 todo tranquilo): una zona se enciende sola cuando piden al menos 2 personas distintas en 15 min y hay menos conductores libres que pasajeros (cuentan precio fijo y ofertados). Paga de Bs 1 a Bs 3 según cuántos conductores faltan, con duración mínima, tope por día y máximo por conductor. El viaje ya tomado conserva su adicional. Interruptor propio por alcance: Prueba encendido, Producción apagado.
  - **Fase 2, aprendizaje** (R40; R41 ciudad con pocos datos): compara cuántos viajes se tomaron con y sin adicional por día y hora, propone programas y, si se enciende «Programar solo lo que ya funcionó» (empieza apagado), los programa solo.
  - Todos los números son de ejemplo. El aspecto de las zonas en el mapa se decide aparte.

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

## Cambiar la maqueta

Se edita en `generador/`, nunca en `proyecto/index.html`:

- `rediseno_a.js` y `rediseno_b.js` (R), `propuesta.js` (P), `config.js` (Q), `hoy_a.js` (A y B), `hoy_b.js` (C y D), `hoy_c.js` (E a J), `interruptores.js` (lista de funciones), `datos.js`, `piezas.js`, `marco.js`, `estilos.css`.
- `capturas/`: una imagen por código (180), con computadora y teléfono. Se rehacen al cambiar la maqueta.
- `python3 -I armar.py` genera la página. Si se usa un icono nuevo: `python3 iconos.py <carpeta de Flutter>` antes (necesita `fonttools` y `brotli`).
