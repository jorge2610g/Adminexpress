## 2027-01-01 · Sin plan, el conductor recibe todos los viajes con comisión

- Regla del propietario: el conductor sin plan recibe también ofertados y «Pedir sin destino», no solo precio fijo. En ofertado paga la comisión sobre el precio acordado; «Pedir sin destino» no tiene precio y no paga. Con plan nada cambia. Aquí cambian los textos y su maqueta.
- En el ranking del campeonato y en los viajes de cada conductor cuenta también «Pedir sin destino» desde el 1 de enero. Migraciones `20270301000000` y `20270301010000` de Expressdelivery.

## 2026-12-31 · Cobro por cancelar: el texto dice la regla correcta

- El pasajero paga si cancela antes de esperar 5 minutos desde que el conductor acepta (o desde que llega); después es gratis. La regla se corrigió en el servidor (Expressdelivery #1369, migración `20270228000000`). Aquí cambia el texto de «Cobros» y su maqueta.

## 2026-12-31 · Reportes, despacho, viajes sospechosos y lo que faltaba para el operador de zona

- Cuarta entrega, solo de su ciudad y en Producción. Reportes (sin «En todas las ciudades»; «Exportar» pide permiso sensible). Demanda y prioridad de conductores: solo mirar. Despacho manual: resumen, no concretadas, por conductor y asignar a mano un viaje que espera (no los de precio propuesto por el conductor). Viajes sospechosos, sancionados, sombrillas y avisos, con permisos nuevos (ver y sancionar, ambos sensibles). Tutoriales de su ciudad (permisos nuevos). Redes sociales de su ciudad (permiso «redes» que ya existía; ahora sí funciona). Quien ya tenía marcado «Despacho manual» lo usa en cuanto se aplique la migración. Quien hoy es de otra ciudad no sale con nombre ni teléfono. El principal no cambia. Necesita la migración `20270226000000_operador_reportes_y_resto` de Expressdelivery, sin aplicar. Sin APK.
- Express Admin 1.1.22 (70), web y Android, pedida por el propietario con los operadores por ciudad. Falta la prueba en navegador y teléfono.

## 2026-12-31 · «Servicios y precios», «Ciudades» y aliados para el operador de zona

- Filas «Servicios», «Precios» y «Ciudades y aliados», solo de su ciudad y en Producción. Servicios: encender, apagar, «Muy pronto» y portada. Precios (dinero): tarifas propias de la ciudad, tramos, lugares, horarios, penalidad de cancelación y botones de oferta. Comisión, límite de deuda y pagos extra por barrio se ven con «Precios» y solo se cambian con un permiso sensible aparte. Ciudades: encender o apagar servicios de la portada y orden de la barra (Restaurante y Súper son del principal). Aliados: ver, crear y editar; la comisión y los cortes piden su permiso. Con solo «Ver» no sale ningún botón de cambiar. Siguen siendo solo del principal: crear ciudades y países, cobertura y datos de la ciudad, catálogo de servicios, tarifas de respaldo, redondeo, demanda, lluvia, reglas de viajes, interruptores, formas de pago, zonas de riesgo y accesos de aliados. El principal no cambia. Necesita la migración `20270225000000_operador_servicios_ciudades` de Expressdelivery, sin aplicar. Sin APK.

## 2026-12-31 · Promociones, banners e inicio de la app para el operador de zona

- Dos módulos nuevos para el operador, solo de su ciudad y en Producción. «Cupones y premios»: ver; crear y editar campeonatos sin premios; y dinero (cupones, premios, regalos, campeonatos con premio y su cierre). «Banners e inicio de la app»: ver y cambiar (banners, fondo de «viaje gratis», subida de imágenes y secciones del inicio), más un permiso sensible para el monto y el estado de pago de los anuncios. De las personas de otra ciudad no se ven nombre ni teléfono, y en los retos de todas las ciudades solo cuentan las cifras de la suya. Con solo «Ver» no sale ningún botón de cambiar y los códigos de regalo se ven tapados. Sin «Restaurantes y Súper», Promociones suma la pestaña «Inicio». Siguen siendo solo del principal: reglas y prioridad de niveles, interruptores y retos de todas las ciudades. Quien tenía «Editar comercios y banners» sigue guardando banners; un operador sin permiso de banners ni de Restaurantes ya no los puede leer. El principal no cambia. Necesita la migración `20270224000000_operador_promociones` de Expressdelivery, sin aplicar. Sin APK.

## 2026-12-31 · «Restaurantes y Súper» para el operador de zona

- El módulo se puede dar a un operador: ve y cambia solo lo de su ciudad, en Producción. Permisos: ver, editar, aprobar locales nuevos, atender pedidos y dinero (tarifas y formas de pago, comisión, cortes, saldos y Express Plus). En el inicio de la app el operador solo cambia las secciones de Restaurante o Súper; los banners siguen siendo del principal. Con solo «Ver» no sale ningún botón de cambiar. Siguen siendo solo del principal: entrar al panel del local, sus correos y contraseñas, locales de demostración, reembolsos, la cuenta de Express, tipos de local, textos generales e interruptores. El principal no cambia en nada. Necesita la migración `20270223000000_operador_restaurantes` de Expressdelivery, sin aplicar. Sin APK.

## 2026-12-31 · Pegar Plus Code o coordenadas en el restaurante

- En la ficha del restaurante, «Buscar dirección» acepta un Plus Code de Google Maps (completo, o corto completado con el centro de la zona), coordenadas o un enlace largo de Google Maps: el pin va a ese punto sin llamar al buscador y la dirección que ven los clientes no cambia. Sin migración ni APK.

## 2026-12-31 · Panamá en el panel: hora, país y moneda

- Con una ciudad de Panamá elegida, «hoy» y las fechas usan su hora (UTC-5 todo el año), y los avisos programados ofrecen «Panamá (America/Panama)» y la proponen solos. Pedido del propietario (abre David). Sin migración ni APK; la base de datos va aparte.
- «Panamá» sale en los requisitos de documentos del conductor (un país desconocido ya no rompe el formulario) y en los requisitos de restaurantes; los beneficios y el resumen de envíos usan USD en sus ciudades.

## 2026-12-30 · «Servicios y precios» muestra lo que ve la app

- Cada vehículo de envío tiene su estado y se puede encender o apagar; «Envíos» también. «Delivery» ya no se lista, lo que no está en el inicio sale «Apagado» y al activarlo vuelve, un modo de precio sin uso sale «—» y «Ciudades» no marca como activo lo que no está en el inicio. Sin migración ni APK. Pedido del propietario.

## 2026-12-30 · Aviso de conductor lejos y «Suspendidos por cancelar»

- Interruptor por ciudad «Aviso de conductor lejos» en «Reglas de viajes» y pestaña «Suspendidos por cancelar» en «Clientes», con «Reactivar» para quien puede bloquear cuentas. Pedido del propietario. Necesita la migración de Expressdelivery, ya aplicada; publicado en la web el 2026-12-30.
- La lista incluye a los conductores que cancelan un viaje de precio fijo lejano, o a los que el pasajero se lo cancela por la espera: cada fila dice «Conductor» o «Pasajero», «Conductores» tiene su propia pestaña «Suspendidos por cancelar» y la de «Clientes» muestra solo pasajeros. Necesita la migración `20270216000000_precio_fijo_lejano_conductor` de Expressdelivery.
- Express Admin 1.1.21 (69) pedida por el propietario para llevarlo al teléfono. Falta la prueba en teléfono.

## 2026-12-29 · «Servidor ocupado» ya no se muestra como falta de internet

- En Producción, «Liberar y buscar otro» chocó con la ubicación del conductor y el panel dijo que no había conexión. Si la base de datos deshace la operación (bloqueo o consulta cortada), ahora dice «El servidor estaba ocupado. Inténtalo de nuevo.»
- En las acciones de un viaje, envío o pedido, si no llega la respuesta se avisa que el cambio puede estar hecho y que hay que revisar antes de repetir. No se reintenta solo.
- El bloqueo se corrige en Expressdelivery con la migración `20270212000000_punto_del_recorrido_sin_bloqueo`. Sin cambio de versión ni APK.
- Express Admin 1.1.20 (68) pedida por el propietario para llevar estos mensajes al teléfono. Falta la prueba en teléfono.

## 2026-12-29 · Redes sociales por país y ciudad

- «Redes y descarga» sigue la ciudad elegida arriba, con tres pestañas: la ciudad, todo el país y General. Pedido del propietario. Gana el enlace de la ciudad, luego el del país y luego el general; cada campo vacío dice qué enlace se está viendo, y «No mostrar» oculta ese botón en ese lugar.
- Los enlaces de hoy son los generales. Siguen siendo comunes a Prueba y Producción. El QR de descarga es uno solo.
- Necesita la migración `20270211000000_redes_sociales_por_pais_y_zona` de Expressdelivery, aplicada. Express Admin instalada sigue editando lo general.
- Express Admin 1.1.19 (67) pedida por el propietario para editar desde el teléfono los enlaces por ciudad y por país. Falta la prueba en teléfono.

## 2026-12-29 · Todo el panel sigue la ciudad y el entorno elegidos arriba

- «Solicitudes» mostraba en Iquique los carnés pendientes de Trinidad, y el número del menú también los sumaba. Ahora los dos usan la ciudad de arriba. Pedido del propietario.
- «Ciudades» muestra solo la elegida arriba, y «Países» solo el suyo. Las de un país sin ninguna ciudad abierta se siguen viendo, porque el selector no las ofrece. «Aprobación automática» también filtra por ciudad.
- «Dinero» (billeteras, retiros, recargas, deudas y ajustes) y los documentos por revisar siguen Producción o Prueba del selector; antes usaban el de la cuenta con la que se entró. El panel se lo dice al servidor en `x-admin-environment`.
- «Movimientos» ya no suma viajes de Prueba en Producción, y perdió «Todas las zonas». Las recargas son solo de la ciudad.
- «Reportes» quitó «En todas las ciudades» cuando hay una elegida. «Quién hizo qué» muestra solo la ciudad y el entorno; lo que no es de ninguna ciudad sale marcado «General».
- «Equipo» muestra a las personas de la ciudad y a quien entra a todas. «Prueba de teléfono» y «Reasignar viaje» solo ofrecen conductores de la ciudad.
- Siguen siendo comunes: ajustes generales, versiones, enlaces, asesores de ventas y, entre Producción y Prueba, la cobertura, las formas de pago y los aliados de cada ciudad.
- Necesita la migración `20270208000000_panel_sigue_ciudad_y_entorno` de Expressdelivery, aplicada.
- Express Admin 1.1.18 (66) pedida por el propietario. Falta la prueba en teléfono.

## 2026-12-29 · Cada tutorial del conductor, en su ciudad y su entorno

- «Avisos y tutoriales › Tutoriales» sigue la ciudad y Producción/Prueba elegidas arriba. Pedido del propietario. Subir, editar, ocultar o borrar un video cambia solo ese lado; el formulario ya no pregunta las zonas.
- Necesita la migración `20270207000000_tutoriales_por_ciudad_y_entorno` de Expressdelivery, aplicada.
- Express Admin 1.1.17 (65) pedida por el propietario: la app instalada (1.1.16) mostraba juntos los de todos los lados. Falta la prueba en teléfono.

## 2026-12-28 · Mapa del viaje en terminados y cancelados, y Express Admin 1.1.16 (64)

- La ficha muestra la ruta calculada, el recorrido real del conductor y dónde terminó o canceló, con «Ver mapa grande». Pedido del propietario. Antes el mapa desaparecía al cerrarse el viaje.
- El recorrido se conserva 90 días. El teléfono del pasajero al pedir se guarda desde hoy, también 90 días, y solo lo ve el panel (migración `20270206000000_mapa_del_viaje` de Expressdelivery).
- APK pedida por el propietario. Lleva también «Pasar a conductor» (#439). Falta la prueba en teléfono.

## 2026-12-28 · A los conductores los puede registrar el administrador

- Ficha del cliente: botón «Pasar a conductor» (solo central). Elige la ciudad; la persona queda en Conductores › Por aprobar y no se le envía ningún aviso.
- «Crear cuenta» de tipo Conductor funciona aunque el registro de la ciudad esté apagado, explica el paso siguiente y dice en español cuándo el correo ya tiene cuenta (`admin-create-app-user`).
- El interruptor «Registro de conductores en esta zona» ahora explica qué oculta. La regla está en el servidor y la app (Expressdelivery, migración `20270205000000`). No cambia la versión.

## 2026-12-28 · Express Admin 1.1.15 (63)

- APK pedida por el propietario junto con Express 1.6.29 (218). Trae el ajuste de «General» del #437: el inicio ya no pide los 4 servicios. Falta la prueba en teléfono.

## 2026-12-28 · «General»: el inicio ya no pide los 4 servicios

- El aviso de «Portada y categorías › General» dice cuándo se ven las secciones: con Restaurante o Súper activo junto con Viajes o Envíos, y solo las del que esté activo. La regla está en la app y el servidor (Expressdelivery #1316). No cambia la versión.

## 2026-12-28 · Express Admin 1.1.14 (62)

- APK pedida por el propietario para que la app del panel se actualice desde ella misma. Trae lo que la web ya tenía desde el #425: precios separados por entorno, formas de pedir, Socure o fotos a mano, una sola foto del conductor y motivos en español. Falta la prueba en teléfono.

## 2026-12-28 · Precios separados en Prueba y Producción

- «Servicios y precios» sigue el selector Prueba/Producción en todas sus pestañas: tarifas, tramos, lugares, horarios (nocturna), demanda, cancelación, redondeo y botones de oferta. Lo que se cambia en un entorno no toca el otro. Antes Prueba mostraba y usaba los precios de Producción (migración `20270202000000_cobros_por_entorno` de Expressdelivery). La lluvia conserva su propio selector. No cambia la versión.

## 2026-12-27 · Carnés: Gemini primero y motivo «aspecto raro»

- Ficha del conductor y «Revisión de documentos»: una sola foto de la persona, «Foto de perfil», que es también la del reconocimiento facial. La «Selfie» del carné ya no sale aparte; al aprobar la foto de perfil queda aprobada también esa copia (migración `20270131000000_una_sola_foto_de_perfil` de Expressdelivery).
- «Quién lee el carné» explica la regla nueva: Didit solo entra en emergencias (el carné sigue dudoso tras 2 repeticiones o Gemini no responde). Antes entraba con cualquier duda.
- En «Quién lee el carné» se elige «Gemini, y Didit si hay dudas» o «Solo Gemini», que es como trabaja ahora el servidor. El motivo `odd_look` sale con palabras. Mismo interruptor (`didit_id_reader_enabled`); no enciende nada. No cambia la versión.

## 2026-12-27 · Interruptor «Revisar la foto de perfil del conductor»

- En la aprobación automática se enciende por ciudad (`driver_photo_quality_enabled`, migración `20270122000000_interruptor_calidad_foto` de Expressdelivery). Encendido en Prueba y apagado en Producción; no enciende nada. No cambia la versión.

## 2026-12-27 · Motivo «foto de perfil mal sacada»

- La aprobación automática muestra con palabras el motivo `photo_quality`: la foto de perfil del conductor no cumplió tres veces y la mira una persona. No cambia la versión ni la base de datos.

## 2026-12-27 · Elegir Socure o fotos a mano (Chile)

- En la aprobación automática, debajo de «Quién lee el carné», la tarjeta «Verificar identidad en Chile» elige «Socure» o «Fotos a mano» (`socure_docv_enabled`). Solo sale con una ciudad de Chile o sin ciudad elegida, y avisa si falta encender la aprobación automática. No enciende nada ni cambia la base de datos.

## 2026-12-27 · Motivos de Socure en español

- La aprobación automática muestra con palabras los motivos de la verificación con Socure (conductores de Chile), en lugar de códigos como `socure_rejected`. No cambia la versión ni la base de datos.

## 2026-12-27 · Formas de pedir un viaje: el panel las entiende

- Interruptor «Más formas de pedir un viaje» (`ride_request_modes_enabled`) en «Servicios y precios › Reglas de viajes».
- Un viaje sin precio dice «Sin precio todavía»; uno sin destino dice «Sin destino» y «Precio acordado entre ellos», sin forma de pago ni PIN, y no se asigna a mano. Asignar uno sin precio exige escribir la tarifa. No cambia la versión ni la base de datos. Maqueta P3b, P6b y R18.
- Depende de las migraciones `formas_de_pedir`, `pedir_sin_destino` y `panel_formas_de_pedir` de Expressdelivery (la última recibe la tarifa al asignar). Probado con datos inventados; falta probarlo con una sesión real.

## 2026-12-27 · Mapa del código siempre al día (PR #424)

- Regla nueva: lo que se agrega, mejora o quita queda reflejado en el mapa en el mismo PR. `mapa.py revisar` avisa si faltan migraciones por guardar y la búsqueda entiende más palabras en español. No cambia el panel ni la base de datos.

## 2026-12-27 · Mapa del código (PR #423)

- `scripts/mapa_codigo/mapa.py` dice en qué archivo está algo, quién lo usa, qué tablas toca y qué puede afectar un cambio, también en Expressdelivery y Express_Restaurante (`--todos`). Cada sesión en la nube instala Graphify y trae la skill `mapa-codigo`. No cambia el panel ni la base de datos.

## 2026-12-26 · Cortes: día configurable, corte manual y desglose por pedido (PR #418)

- «Restaurantes y Súper › Cortes», en Chile y Bolivia: tarjeta «Día del corte» (lunes a domingo, por ciudad y entorno), «Hacer corte ahora» con elección de locales y resumen antes de confirmar, y desglose por pedido en «Semana en curso» y en los cortes cerrados (privado de Express). La ficha del local usa el día elegido. Configurar y cortar: solo quien el servidor permite.
- Depende de la migración `20270101010000_cortes_configurables_y_manuales` de Expressdelivery, aplicada el 2026-12-27. La pantalla se vio solo con datos inventados; falta probarla con una sesión real. En Android, con la próxima APK del panel. Maqueta R16b a R16f.

## 2026-12-27 · Express Admin 1.1.13 (61): horarios que pasan la medianoche

- En el editor del restaurante ya se puede cerrar a las 00:00 o de madrugada («Cierra al día siguiente»). Solo se rechaza abrir y cerrar a la misma hora. El servidor ya aceptaba esas horas.
- APK para que la app del panel se actualice desde ella misma. Falta la prueba en teléfono.

## 2026-12-27 · Express Admin 1.1.12 (60)

- APK pedida por el propietario para que la app del panel se actualice desde ella misma. Lleva los Cortes configurables, el corte manual y el desglose por pedido (#418), la devolución automática de Mercado Pago (#419) y el arreglo de «Cambiar correo» (#417).
- Queda escrita la regla del propietario en `AGENTS.md` y `CLAUDE.md`: «genera APK» es un solo paso y cada app llega sola a su destino.
- Falta la prueba en teléfono.

## 2026-12-27 · Devolución automática del local (publicado)

- Interruptor nuevo «Devolución automática del local» en las reglas de pedidos y, al reembolsar, el aviso «Mercado Pago está procesando la devolución» cuando aún no está confirmada. Panel y maqueta. Depende de la migración `20270102000000_devolucion_automatica_mercado_pago` y de las funciones de Expressdelivery, ya aplicadas. Encendido en Prueba y, en Producción, solo en Iquique.

## 2026-12-26 · «Cambiar correo»: borrar la cuenta vacía que ocupa el correo (PR #417)

- Si el correo nuevo lo ocupa una cuenta vacía (el conductor entró con Google y se creó sola una de pasajero), el panel avisa y ofrece «Borrar cuenta vacía y cambiar correo» en un paso. Con actividad, o con un teléfono distinto al del conductor, no se puede usar. Panel, función `admin-driver-email` y maqueta. Depende de la migración `20270101000000_liberar_correo_de_cuenta_vacia` de Expressdelivery.
- El correo cortado al final (por ejemplo «@gmail.c») ya no se acepta.

## 2026-12-26 · «En vivo» dibuja la zona real de la ciudad (PR #416)

- Express Admin 1.1.11 (59), pedida por el propietario («lánzame de nuevo la APK»).

- Una ciudad con zona dibujada salía en «En vivo» como un círculo, con el radio viejo. Ahora se dibuja su polígono, igual que en «Ciudades»; el círculo queda solo para las ciudades por radio. Si la cobertura no carga, no se dibuja nada. Panel y maqueta.

## 2026-12-26 · «Actualización crítica» vuelve a abrirse (PR #415)

- Express Admin 1.1.10 (58), pedida por el propietario («genera APK»).

- «App y pruebas → Versiones»: con una versión más nueva en prueba interna, el panel tomaba esa y no dejaba abrir el aviso ni la actualización crítica de la que está en Google Play. Ahora usa siempre la confirmada en Producción; el botón se llama «Aviso y actualización crítica». Panel y maqueta (R32).

## 2026-12-26 · Express Admin 1.1.9 (57), pedida por el propietario (PR #414)

- Lleva a Android lo publicado en la web desde la 1.1.8: adicionales por barrio, ofertado y precio fijo, mapas con Mapbox, liquidaciones claras, «Llamadas con Stream» y la salida al cerrarse la sesión.

## 2026-12-26 · Texto de «Llamadas con Stream» (PR #413)

- El interruptor dice qué hace ahora: Stream es el servicio principal, ZEGO entra solo si Stream se cae (Expressdelivery #1239) y en Producción se enciende cuando la app nueva sea obligatoria. Panel y maqueta.

## 2026-12-26 · Plan sin comisión, o precio fijo con comisión y límite de deuda (PR #411)

- «Ofertado y precio fijo» (R42, R43): con plan el conductor elige y no paga comisión; sin plan recibe solo precio fijo con comisión y puede deber hasta «Cuánto puede deber». Se quitan el saldo mínimo y el aviso de saldo bajo. Nuevos grupos (Sin plan, con plan y En pausa por deuda), «Deuda total» y «Debe Bs X» en la lista.
- Ficha del conductor, «Cómo trabaja» (R44): qué recibe, plan o sin plan, saldo o deuda, comisiones del mes y pausa. En Conductores, «En pausa por deuda».
- Maqueta R42 a R44 al día. En Bolivia el valor de fábrica de «Cuánto puede deber» es Bs 5 (#412). Depende de la migración nueva de Expressdelivery; falta probarlo con una sesión real.

## 2026-12-26 · Ofertado y precio fijo (PR #410)

- «Servicios y precios» › «Ofertado y precio fijo» (R42, R43): interruptor «El conductor elige cómo trabaja» por ciudad y entorno, comisión, saldo mínimo, aviso de saldo bajo, envíos con comisión, ejemplo de la cuenta y qué eligió cada conductor. Solo super administrador.
- Ficha del conductor: bloque «Cómo trabaja» (R44), de solo lectura. En Conductores, el motivo «Precio fijo en pausa por saldo».
- Encendido en Prueba y apagado en Producción; apagado, la ficha y los conductores siguen como antes. Servidor: Expressdelivery #1225 y #1226. Falta probarlo con una sesión real.

## 2026-12-26 · Adicionales: interruptor por barrio

- Cada barrio se enciende o apaga al momento (sin «Guardar»); apagado no paga por horario ni por demanda y conserva su monto y su dibujo. Usa `admin_zone_extras_place_set_v1` (Expressdelivery #1223), aplicada y probada en el servidor; falta probar la pantalla con una sesión real. Maqueta actualizada.

## 2026-12-26 · Adicionales por barrio: por horario y por demanda (PR #407)

- Las zonas pasan de cuadritos a barrios dibujados en el mapa (claro, como el panel; montos en píldora azul), comunes a «Por horario» y «Por demanda»; vale para precio fijo y ofertados y, si coinciden, se paga solo el mayor.
- «Por demanda»: ajustes, «Ahora mismo», «¿Por qué?», apagar y «Lo que pasó hoy», con refresco cada 30 s.
- Necesita la migración `20261231140000` de Expressdelivery (sin aplicar); con el servidor anterior avisa «Actualizando el sistema». No probado contra el servidor real.
- Maqueta R35, R35b, R35c y R36 a R39.
- Todos los mapas del panel pasan a Mapbox streets-v12 (`AdminMapTiles`), con logo y «© Mapbox © OpenStreetMap». Los despliegues necesitan el secreto `MAPBOX_PUBLIC_TOKEN`; sin él avisan y queda OpenStreetMap.

## 2026-12-25 · Maqueta: adicionales que se encienden solos (PROPUESTA, sin aplicar)

- R37 a R41: «Por demanda» (se enciende donde hay más pasajeros distintos pidiendo que conductores libres) y «Lo aprendido» (repite los días y horas que dieron resultado). El propietario pidió empezar por la demanda.
- Decisión del propietario: el adicional contará también en viajes ofertados. La app y la base todavía pagan solo precio fijo.

## 2026-12-25 · Adicionales: cuadritos de 50 m, zonas como polígono y detalle según el acercamiento, pedido por el propietario

- De lejos cada zona es un polígono relleno (45 %); los cuadritos aparecen al acercar (12 a 24 px de ancho). Solo se dibujan los que están a la vista y la geometría se guarda.
- «Dibujar zona» muestra el polígono por los puntos exactos tocados, también sin rejilla; al tocar «Listo» entran los cuadritos con el centro dentro (o el tocado, si no entra ninguno), sin pisar otras zonas; hasta 2000 por zona.
- El monto va dentro de su zona, sin pisar otro; de lejos se achica o se oculta, y la zona que se edita no lleva etiqueta.
- El tamaño llega del servidor (migración `20261231120000` de Expressdelivery, aplicada). Maqueta R35 y R36.

## 2026-12-25 · Si el servidor cierra la sesión, el panel sale solo al ingreso

- Al detectar `session_closed` (al abrir, al volver, cada 30 s o en cualquier petición) se cierra la sesión local y queda el ingreso con «Tu sesión se cerró. Vuelve a entrar.». Necesita la parte del servidor (`session_alive_v1` y el 401), que va en Expressdelivery.

## 2026-12-25 · «Ir al panel del restaurante» en Prueba, reportado por el propietario

- El portal decía «Esta cuenta pertenece a otro entorno»: la cuenta temporal de Prueba no estaba en el grupo de probadores. `admin-restaurant-access` la agrega en cada entrada. Edge Function ya desplegada; sin cambios en la web.

## 2026-12-25 · Ventana «Pedido» de Delivery rediseñada, pedida por el propietario

- Todo en español: reparto del dinero que suma lo que pagó el cliente, «Quién le debe a quién» solo con saldos pendientes y su explicación, confirmación antes de marcar una deuda como pagada, conversación por persona con la foto del comprobante. La lista de pedidos deja de mostrar códigos. «Confirmar pago al repartidor» solo sale cuando el servidor lo acepta; con el pedido ya entregado se marca como las demás deudas. Sin cambios de base de datos ni de funciones. Maqueta C7 a C7d.

## 2026-12-25 · Interruptor «Llamadas con Stream» en «Durante el viaje» (#400, con Expressdelivery #1192)

- Nueva fila `stream_calls_enabled` después de «Llamada gratis por internet», también en la maqueta. Encendido solo en Prueba; migración `20261229080000` de Expressdelivery aplicada.

## 2026-12-24 · Express Admin 1.1.8 (56), pedida por el propietario (#399)

- Lleva a Android las fotos de los pedidos de restaurante y súper en la ficha del servicio, ya publicadas en la web.

## 2026-12-24 · Fotos de los pedidos de restaurante y súper en la ficha del servicio

- La ficha de un pedido hecho en la app con repartidor muestra «Fotos del pedido» (al recoger y al entregar), igual que la de un envío. Lee `admin_order_photos_v1` (migración `20261228080000` de Expressdelivery, aplicada): sin la función, sin repartidor o en pedidos anteriores, la ficha sigue igual. Maqueta con su ejemplo.

## 2026-12-24 · Ficha del conductor: fotos del vehículo y «Pedir otra foto»; el aviso «Documento por revisar» abre su ficha. Migración `20261226090000` de Expressdelivery, aplicada.

## 2026-12-24 · Express Admin 1.1.7 (55), pedida por el propietario (#397)

- Lleva a Android lo ya publicado en la web desde la 1.1.6: Inicio con los cuatro servicios, listas que abren en lo pendiente, adicionales por zona y hora, fotos del vehículo con «Pedir otra foto» y fotos de los envíos.

## 2026-12-24 · Fotos también en el repartidor que pide un restaurante

- La ficha de ese servicio muestra las dos fotos, con la misma sección «Fotos del envío». Depende de la migración `20261227080000` de Expressdelivery (aplicada); el código del panel no cambia. Maqueta con su ejemplo (P22).

## 2026-12-24 · Fotos del envío en la ficha del servicio

- La ficha de un envío (de empresa o de la app) muestra «Al recoger» y «Al entregar», con su hora y en grande; sin foto, el motivo, «Todavía no» o «No se tomó». Lee `admin_shipment_photos_v1` y el bucket privado `parcel-evidence` (migración en Expressdelivery); si la función falta o falla, la ficha sigue igual. Maqueta igual.

## 2026-12-24 · Adicionales por zona y hora en «Servicios y precios» (maqueta R35)

- Pestaña «Adicionales» (solo administrador central): interruptor `driver_zone_extras_enabled` por ciudad y entorno (con confirmación al encender en Producción), horarios, zonas de cuadritos en el mapa, límites, días y qué cuenta (solo precio fijo). Usa `admin_zone_extras_get_v1` y `admin_zone_extras_save_v1`: la migración de Expressdelivery ya está aplicada en la base.

## 2026-12-24 · Inicio con los 4 servicios en «General» y listas que abren en lo pendiente (PR #392)

- **«Portada y categorías › General»** edita el inicio de la app debajo del mapa: ordenar, encender, editar, agregar y eliminar secciones de banners, categorías, locales y productos (`admin_home_sections_list/save/order/delete`, por ciudad y entorno). La app lo muestra solo con los 4 servicios activos. Los tipos de local y «Nombre y textos de la portada» pasan a «Ajustes».
- **Listas (pedido del propietario):** Conductores abre en «Por aprobar», Clientes en «Nuevos» y Locales en «Pendientes»; «Todos» va al final. Al buscar se pasa sola a «Todos» y al borrar vuelve.
- La lista de locales ya no pide lo de la portada. Maqueta igual.

## 2026-12-24 · Editar zona: Restaurante y Supermercado mandan sobre Market (PR #391)

- **Corregido:** al editar una ciudad de un país distinto del elegido arriba, el formulario mostraba y guardaba el país equivocado.
- Se quitó la casilla «Express Market · Delivery»: quedan los selectores Restaurante y Supermercado. Con alguno en «Activo» se abre Market en la zona (y el canal del entorno); sin ninguno, se cierra. Un «Activo» guardado con Market cerrado (canal o zona) se muestra «Oculto». Abrir usa `admin_open_zone_market_v1` (migración pendiente en Expressdelivery); si faltan las tarifas de entrega de la ciudad, no se guarda nada.
- Tarjetas de Ciudades, texto de «Barra de la app» y «Muy pronto» de vehículos alineados con lo que hace la app. Maqueta igual.

## 2026-12-24 · Express Admin 1.1.6 (54): accesos del Inicio de dos en dos (#390)

- En el teléfono los seis accesos son cuadros de dos en dos, con número, icono y título. En la computadora no cambian. Panel, maqueta y APK, pedido por el propietario.

## 2026-12-24 · Express Admin 1.1.5 (53), web y APK (#389)

- La app Android trae el diseño nuevo del panel (#386, #387 y #388). Pedido por el propietario.

## 2026-12-24 · Inicio: las tarjetas siempre a la vista (#388)

- Los seis accesos del Inicio se ven siempre (cada persona, los de sus permisos): primero los que tienen algo pendiente; los que están en cero, en gris. Pedido del propietario. La maqueta cambia igual.
- «Dinero por aprobar» ya suma los cortes de locales por revisar. Si un número no se pudo leer sale «—», no un cero.

## 2026-12-24 · El panel, igual a su maqueta (#386)

- Los 18 módulos, sus pestañas, fichas y ventanas, en computadora y teléfono, siguen la maqueta: colores, letra, tarjetas, tablas, interruptores, botones y textos. No cambian llamadas al servidor, permisos ni dinero.
- Piezas comunes nuevas: `AdminWindow`, `AdminSwitch`, `AdminFields`, `AdminMoreOptions`. Los campos poco usados quedan en «Más opciones» de su ventana.
- Comparador de maqueta y panel: `tool/comprobar/comparar.sh` y `maqventanas.js`.
- Lo que quedó distinto y por qué: informe al final de `docs/CONTINUAR_MAQUETA_PANEL.md`.

## 2026-12-24 · Rediseño del panel, partes 3 y 4: todos los módulos (#385)

- Pantallas nuevas, con las mismas funciones: Clientes, Alertas, Soporte, Restaurantes y Súper, Servicios y precios, Promociones, Asesores de ventas, Dinero, Avisos y tutoriales, Equipo, Ciudades, Reportes, y App y pruebas.
- Equipo: permisos «Nada», «Ver» o «Todo» por módulo. Los botones que piden un permiso ya no aparecen sin él.
- Dinero: una sola bandeja «Por aprobar» con retiros, recargas y cortes de locales; confirmación con persona, monto y moneda.
- Reportes: pedidos por día, por servicio y por qué no se concretan; «Quién hizo qué» solo para el administrador central.
- Demanda: cuántas veces subió o bajó el precio en 30 días. Se quitaron la simulación por ciudad y los ajustes de Prueba, que no tenían efecto. No cambian precios ni reglas.
- Arreglos: «15.000» en un ajuste de saldo se leía como 15; un aviso podía enviarse dos veces con dos toques; el contador de viajes sospechosos daba siempre 0; «Asesores de ventas» no salía en el menú.
- Usa la migración `panel_demanda_reportes_y_permisos` (repositorio Expressdelivery), ya aplicada.
- Regla fija de modelos para los agentes en `CLAUDE.md`.

## 2026-12-24 · Maqueta al día con Conductores y Solicitudes (#384)

- R5 a R10 iguales a lo publicado y R34 con lo hecho, lo que falta y lo que necesita servidor. Capturas del grupo R rehechas. Solo documentación.

## 2026-12-24 · Rediseño del panel, parte 2: Conductores y Solicitudes (#383)

- Conductores (`lib/admin_drivers_board.dart`): lista con buscador, pestañas con cantidad y qué hace cada uno ahora, servicios, nota, plan, saldo y si algo le impide recibir pedidos. Los operadores no ven dinero.
- Ficha del conductor con pestañas: Resumen («¿Puede recibir pedidos?»), Documentos, Servicios, Datos y vehículo, Viajes, Dinero e Historial.
- Solicitudes (`lib/admin_driver_requests.dart`): una sola bandeja con conductores nuevos, documentos con dudas, servicios y cambios de perfil; al lado, Respondidas y Aprobación automática (con la lectura de documentos).
- Las reglas de la app del conductor están en Conductores → Ajustes.
- Usa la migración de solo lectura `admin_conductores_y_clientes_resumen` (repositorio Expressdelivery), ya aplicada.
- Lo que falta del rediseño, para quien siga: `docs/REDISENO_PANEL_PENDIENTE.md`. Comprobación visual con datos inventados en `tool/comprobar/`.

## 2026-12-24 · Rediseño del panel, parte 1: menú, selector e Inicio (#382)

- El menú pasa de 30 entradas a 18 módulos (`lib/admin_shell.dart`). Ninguna pantalla se quitó: las que comparten módulo son pestañas en una sola fila, con sus reglas al lado.
- Un solo botón arriba para elegir ciudad y Producción o Prueba, para todo el panel. Dice «Producción y Prueba» cuando la pantalla no se separa por entorno. Lo que se fija con «Abrir siempre en …» sigue guardado en la cuenta.
- Números en Pedidos, Alertas, Soporte, Solicitudes y Dinero. En el teléfono, barra inferior con Inicio, Pedidos, En vivo, Conductores y Más.
- Inicio nuevo (`lib/admin_home.dart`): lo que espera respuesta, lo que pasa ahora y el día por hora y por servicio.
- «Restaurantes y Súper» no aparece si la ciudad no tiene ninguno activo ni en «Muy pronto».
- Las ventanas del panel ya usan su mismo diseño.

## 2026-12-24 · Campeonatos y retos con la hora de la ciudad (#381)

- Los campeonatos nuevos van de medianoche a medianoche de la ciudad (antes, de 00:00 a 00:00 UTC: en Trinidad cerraban a las 20:00). Al editar uno antiguo se conserva su día.
- Servidor (`dia_con_hora_de_la_ciudad`): los retos y las cifras del Dashboard cambian de día a la medianoche de su ciudad.
- Datos corregidos con autorización del propietario: el campeonato de diciembre y el cupón MIPRIMERVIAJE de Trinidad terminan a la medianoche de Bolivia.

## 2026-12-24 · «Hoy» se cuenta con la hora de la ciudad (#380)

- A las 23:00 de Bolivia el panel ponía en cero los pedidos de Trinidad: el día se calculaba con la hora del aparato (Chile, una hora más).
- Pedidos y viajes, Inicio, despacho, pagos, suscripciones y el resumen de locales usan ahora el reloj de la ciudad elegida (`lib/core/admin_zone_clock.dart`), con el cambio de horario de Chile.
- Los cupones, retos, anuncios, banners y el fondo de «viaje gratis» también se guardan y se muestran con esa hora. Los ya guardados no se tocaron: los creados para Trinidad desde un equipo en hora de Chile terminan a las 23:00.

## 2026-12-24 · Maqueta: capturas de las 174 pantallas (#379)

- Se suman las del rediseño (R) y de Configuración ordenada (Q), y se quitan 11 de pantallas que ya no existen. Solo documentación.

## 2026-12-24 · APK del panel 1.1.4 (#378)

- Versión 1.1.4 (52) para Android, con todo lo que esperaba: Configuración ordenada por módulos (#375), operador de ciudad (#377) e «Ir al panel del restaurante» por entorno. Se ofrece dentro de la app.
- Documentación del panel al día: guía de inicio y README.

## 2026-12-24 · «Ir al panel del restaurante» respeta el entorno elegido (#378)

- Antes entraba con cualquier cuenta activa del local: con Producción arriba podía abrir la de Prueba, sin sus pedidos ni la cuenta de Express.
- Ahora usa una cuenta temporal de Express por entorno: Producción abre Producción y Prueba abre Prueba, aunque el local no tenga cuenta ahí. Solo pertenece al último local abierto y no aparece entre las cuentas del local.
- Función `admin-restaurant-access` (la copia del repositorio estaba atrasada). La app 1.1.3 del panel no envía el entorno: abre el de la cuenta del administrador.

## 2026-12-24 · El operador de ciudad puede usar lo que tiene marcado (#377)

- «Por revisar» aparece para el operador con «Revisar documentos», solo con los de su ciudad y sin las herramientas generales. Cada caso dice de qué conductor es.
- Con las migraciones `20261225163000` y `20261225164000` de Expressdelivery (aplicadas) también sube fotos y documentos, guarda la ficha, cambia tamaños de paquete, ve los datos leídos y resuelve SOS.
- «Cambiar correo» queda solo para administradores centrales. En Operadores, los módulos sin preparar dicen que marcarlos no da acceso.

## 2026-12-24 · Maqueta: rediseño completo del panel (#376)

- Grupo R de la maqueta (R1 a R34): menú de 18 entradas, Conductores, Solicitudes, Clientes, Servicios y precios y el resto de los módulos con el estilo de «Pedidos y viajes».
- Es una propuesta: el panel no cambia hasta que el propietario la apruebe. R34 anota lo que necesita servidor nuevo.

## 2026-12-24 · Configuración ordenada por módulos (#375)

- «Configuración» queda con el modo mantenimiento (pide confirmación) y los últimos cambios. «Configuración avanzada» desaparece.
- Nuevos: «Reglas de viajes» (búsqueda y ofertas, programados, durante el viaje) y «Enlaces y redes». Pestañas de reglas en Solicitudes de conductores, Conductores, Clientes, Restaurantes y Delivery, Beneficios, Billeteras, Tarifas, Tutoriales y Cuentas de prueba.
- Cada interruptor cambia solo la ciudad elegida; «Otras ciudades» muestra las demás y Prueba. Mismas claves y permisos de antes.
- Al guardar un ajuste global solo se envía lo que cambió; lo demás conserva su valor del servidor.
- Se quitan de la pantalla los controles que la app no lee. No se borra nada en la base de datos.
- Android: espera el próximo APK del panel.

## 2026-12-24 · Maqueta: Configuración ordenada por módulos (#374)

- Grupo Q de la maqueta del panel: cada ajuste de «Configuración» y «Configuración avanzada» en su módulo, y qué se quita porque no hace nada (Q14). Es una propuesta: el panel no cambia hasta que el propietario la apruebe.

## 2026-12-24 · APK del panel 1.1.3 (#371)

- Versión 1.1.3 (51) para Android, con el PIN del cliente (#369) y la zona predeterminada (#370). Se ofrece dentro de la app a quien tenga la 1.1.2.

## 2026-12-23 · Zona predeterminada del panel (#370)

- Debajo de País y Zona hay un botón «Fijar …»: el panel abre siempre en esa zona. Se guarda en la cuenta, así vale en la web y en la app Android; se puede cambiar o quitar cuando se quiera. El servidor sigue decidiendo qué zonas puede ver cada cuenta.
- Al renovarse la sesión (cada hora, más o menos) el panel ya no se reinicia ni olvida la sección y la zona abiertas.
- Android: espera el próximo APK del panel.

## 2026-12-23 · PIN del cliente en la ficha (#369)

- La ficha de «Pedidos y viajes» muestra el PIN del pasajero (hasta que empieza el viaje) y el PIN de entrega de Restaurante y Súper (con repartidor asignado, hasta entregar), con botón para copiar. Sirve si el cliente se queda sin internet: si aún no tenía código, se crea y su app muestra el mismo.
- Lo ve quien ya puede iniciar o completar sin PIN: administrador principal y operadores con ese permiso. Los envíos no usan PIN.
- Servidor en Expressdelivery: migración `20261225161000`.

## 2026-12-23 · La app del panel avisa y se actualiza sola (#368)

- Express Admin busca versiones nuevas al abrir, al volver y cada media hora. Si hay una, avisa «Actualización disponible», la descarga con su avance y abre el instalador de Android. También hay un botón «Buscar actualización» en el menú. Solo en la app Android; la web se actualiza sola.
- Cada APK que compila `android-release.yml` se guarda en un archivo privado y se anuncia a todos los que entran al panel, con el texto de `novedades`. La app comprueba la huella del archivo y Android, la firma.
- El APK pesa menos: las librerías van comprimidas.
- Servidor en Expressdelivery: migración `20261225160000` y función `admin-build-worker`. Versión 1.1.2 (50).

## 2026-12-23 · Comprobantes de Pruebas desde la ficha (#367)

- El administrador principal ve, aprueba y rechaza los comprobantes de transferencia desde la ficha del pedido también en Pruebas. Servidor: `admin_order_receipt_v1`, migración `20261225155000` de Expressdelivery.

## 2026-12-23 · Versión correcta en la pantalla de entrada (#366)

- La entrada del panel decía «v1.0.1 · build 2»; ahora dice la versión real y una prueba impide que se vuelva a quedar atrás.

## 2026-12-23 · «Pedidos y viajes» y panel ajustado al teléfono (#365)

- Menú nuevo «Pedidos y viajes»: viajes, envíos, restaurantes y súper en una sola lista, como la propuesta de la maqueta. Reemplaza «Viajes» y «Despacho manual», y los pedidos y envíos que estaban en «Restaurantes y Delivery».
- Ficha igual para los cuatro servicios: mapa, personas con llamada, WhatsApp y chat, productos, pago e historial. Asignar, reasignar (también tras el retiro, con advertencia), liberar sin cancelar, cancelar con motivo y reembolsar. Solo el administrador principal reembolsa.
- Dashboard con «Necesitan atención» y «Hoy por servicio»; el mapa en vivo muestra y filtra los cuatro servicios. Un servicio apagado no se nombra, pero sus pedidos abiertos siguen visibles.
- Liquidaciones por país: en Chile, la cuenta de Express donde transfieren los locales; en Bolivia, el pago al QR de cada local, con la comisión del efectivo descontada y corte los lunes.
- Las 32 secciones revisadas a 360 px: los botones bajan bajo el título, las cifras van de dos en dos, los importes ya no se cortan y no quedan textos en inglés.
- Iconos nuevos de la app. Servidor en Expressdelivery: migraciones `20261225150000` a `20261225154000` y función `admin-order-refund`. Versión 1.1.1 (49).

## 2026-12-23 · App Android del panel con avisos al teléfono (#364)

- Proyecto Android `com.expressdelivery.admin` («Express Admin») con el mismo panel de la web.
- Avisos con la app cerrada: SOS (suena hasta abrirlo), soporte, recargas y retiros, conductor nuevo, cambio de foto/nombre/teléfono, documento por revisar, pedido o envío sin repartidor, local que no responde y repartidor o conductor que suelta un servicio, con su motivo. Al tocarlos se abre su sección con su entorno, país y zona.
- Cada cuenta recibe solo lo de sus entornos y, el operador, solo lo de su zona y sus permisos. Al cerrar sesión deja de recibirlos.
- Servidor en Expressdelivery: migración `20261225100000_avisos_app_admin.sql` y función `merchant-push`.
- «Ir al panel del restaurante» se abre dentro de la app, a pantalla completa, con todos los ajustes del portal; WhatsApp, llamadas y otros enlaces salen a su app. En la web sigue abriéndose en otra pestaña.
- Liquidaciones rediseñadas: lo que te deben, lo que Express debe a cada local por cobros con QR (con su cuenta bancaria), semana en curso, filtros, pedidos de cada corte y comprobante ampliable.
- Tarifas: en Pruebas se guardaba una copia que la app nunca leía; ahora se ven las tarifas reales y se cambian en Producción. Tarifas de Delivery: aceptan «1,5», un número mal escrito ya no se guarda como 0 y se quita «Base repartidor», repetido de «Recogida».
- Banner de un local desde su ficha: sale solo en su ciudad y abre su menú. Todo rechazo del servidor se avisa con palabras claras.
- Firma propia de la app (`android-release.yml`, función `admin-build-worker`). Versión 1.1.0 (48). El APK solo se genera por orden del propietario.

## 2026-12-23 · Maqueta completa del panel (solo documentación)

- `docs/maquetas/flujo-panel/`: 133 pantallas en computadora y teléfono, con lo que existe hoy y la propuesta «Pedidos y viajes» para manejar viajes, envíos, restaurante y súper en una sola lista. Sin cambios en el panel ni en el servidor.

## 2026-12-21 · Agente revisor renombrado a `explorador` (PR pendiente)

- El agente `explore` (Haiku) pasa a llamarse `explorador` (`.claude/agents/explorador.md`) para no confundirse con el agente «Explore» que trae Claude Code. Sin cambios en el panel.

## 2026-12-23 · Texto del interruptor «El local puede cambiar el pago»

- Panel: `marketplace_pickup_release_enabled` ya no bloquea el retiro (Expressdelivery #1149); cambia su nombre y explicación. Mismo interruptor y mismos valores.

## 2026-12-22 · Interruptor «Recoger y entregar solo cerca (200 m)»

- Panel: interruptor por alcance nuevo en Control de funciones, `service_arrival_radius_enabled` (grupo Restaurantes y envíos). Ya existe en el backend de Expressdelivery (migración `20261223140000`), apagado en todas partes.

## 2026-12-21 · Barra de la app: orden de los botones por zona (rama claude/orden-barra-servicios)

- Panel: en el editor de zona, «Barra de la app» ordena Viajes, Restaurante, Envíos y Supermercado (subir/bajar, estado, vista previa, «Guardar orden» y «Volver al orden normal») por zona y entorno. Usa las RPC `admin_zone_service_bar_order_v1` y `admin_set_zone_service_bar_order_v1`.

## 2026-12-20 · Delivery: banners, categorías y secciones por servicio (PR pendiente)

- Panel: «Banners y categorías» tiene selector General | Restaurantes | Supermercado. Cada servicio edita sus propios banners (ahora con foto), secciones del inicio y «Categorías del servicio» (nombre, etiqueta, foto, orden, activa, disponible). El editor del comercio suma «Categorías del local» (chips de su servicio). Usa las RPC `_v2` y de categorías de servicio.

## 2026-12-20 · Delivery: encabezados propios y alta de comercios por el administrador (PR pendiente)

- Panel: Restaurantes y Supermercado tienen encabezado y conteo propios (sin «Express Market / configuración compartida»); los botones y diálogos dicen supermercado en esa pestaña. El editor del comercio suma «Crear cuenta de acceso» (Edge `admin-create-app-user`, solo super_admin): muestra la contraseña temporal una vez y vincula el correo como dueño. Solicitudes y requisitos de restaurantes quedan ocultos con `kMerchantSelfSignupEnabled = false` (se muestran si hay solicitudes pendientes).

## 2026-12-20 · Delivery: pestaña Supermercado separada de Restaurantes (PR pendiente)

- Panel: en Delivery hay una pestaña nueva «Supermercado» tras «Restaurantes». Restaurantes lista solo comercios con category_key distinto de `markets`; Supermercado solo `markets`, con las mismas tarjetas y acciones, y «Nuevo comercio» crea con la categoría de cada pestaña. Solicitudes, demos y requisitos de restaurantes quedan solo en Restaurantes. Los botones del Resumen apuntan a las pestañas desplazadas.

## 2026-12-20 · El panel muestra el motivo real de los errores del servidor (PR pendiente)

- Panel: `friendlyError` muestra el mensaje en español de las funciones del servidor (`raise exception`, código P0001), p. ej. «No existe una cuenta Express con ese correo». Los demás errores SQL siguen con el mensaje genérico.

## 2026-12-20 · Módulos y Market respetan «Mostrar datos» Prueba/Producción (PR pendiente)

- Panel: Servicios (sección 16) y Requisitos de comercios pasan al selector «Mostrar datos» y usan las funciones `_env_v1`. Market (ajustes, categorías, banners, secciones de inicio, fase 2) y la ficha del local leen y guardan solo el entorno elegido y conservan el otro. El editor de zona agrega el estado de Restaurante y Supermercado (Activo / Muy pronto / Oculto) con `admin_zone_market_modules_v1` y `admin_set_zone_market_module_v1`.

## 2026-12-20 · Interruptores de liberar pedido y nuevo inicio del pasajero (PR pendiente)

- Panel: dos interruptores por alcance nuevos en Control de funciones: `marketplace_pickup_release_enabled` (grupo Restaurantes) y `passenger_service_bar_enabled` (grupo Pasajero). Ya existen en el backend de Expressdelivery: Prueba encendido, Producción apagado.

## 2026-12-19 · Documentación reorganizada y panel con #345

- Publicado `ca34981` (#345, «Mostrar datos» Prueba/Producción arriba en Zonas y portada guardada por entorno), 1.0.2+47, el 2026-12-19 04:24 UTC.
- `docs/START_HERE_ADMINEXPRESS.md` reescrito como punto de partida (mapa del código, cómo publicar con `[deploy-admin-central]`, estado). Los documentos de octubre pasaron a `docs/historico/` (sin instrucciones vigentes). `AGENTS.md`, `README.md` y `CLAUDE.md` apuntan a la lista nueva. Se quitó el aviso obsoleto de una app «Express Repartidor» separada.

## 2026-12-18 · Panel publicado con #340 y #342

- `admin.expressviajes.online` sirve `bda07ec` (desplegado el 2026-12-18 01:16 UTC con el workflow manual, run 50199566009, en verde). Incluye el interruptor del mapa en vivo del repartidor (#340) y el selector Prueba/Producción de servicios de zona (#342). Sin QA visual con sesión.

## 2026-12-18 · Estado del panel y cambios del 2026-12-09 al 2026-12-18

- Este registro no se llevó entre el 2026-11-26 y el 2026-12-18; el historial completo está en los PR de GitHub. Estado verificado de Express en `Expressdelivery/docs/CURRENT_STATE_HANDOFF_20261027.md`.
- **Publicado:** `admin.expressviajes.online` sirve `4b817a9` (#339), desplegado el 2026-12-16 (1.0.2+47).
- **Unido sin publicar:** #340 (interruptor del mapa en vivo del repartidor) y #342 (editor de zona: servicios por entorno con selector Prueba/Producción). `main` = `dad45c3`. El despliegue solo corre con `[deploy-admin-central]` en el mensaje del commit o con el workflow manual («PUBLICAR ADMIN CENTRAL»).
- Unidos del 2026-12-09 al 2026-12-18: interruptores de Didit y de llamadas por internet, normal y WhatsApp (#317–#319); editor de secciones del inicio de Delivery (#320); pago mixto billetera + efectivo (#321); cupones de regalo en tanda con PDF (#322, #323); revisar saldo, billetera y viajes programados con precio fijo (#324–#326); reglas y QR de retiro del conductor (#327, #328); sección Tutoriales y tutoriales obligatorios por alcance (#329, #330, #332); posiciones de pantalla completa y URL de banner opcional (#331, #333); agentes `programador`/`explore` (#334); textos de viajes sospechosos (#335); cambiar correo del conductor (#336); buscador por nombre, correo y teléfono (#337); rediseño de restaurantes y comisión de Express (#338, #339).

## 2026-11-25 · Banners: validación persistente, calendario y datos internos

- El formulario valida antes de cerrarse y conserva todos los campos si faltan datos o falla el guardado. El error se muestra dentro del diálogo y solo se cierra después de guardar correctamente.
- Título y descripción se identifican como internos; se elimina URL de imagen y el texto del botón. Cada imagen se carga desde archivo y tiene su URL HTTPS de destino.
- Inicio/fin se eligen con calendario, permiten quitar fecha y la fecha de fin cubre el día seleccionado. El fin anterior al inicio se rechaza sin cerrar el editor.
- Publicado en PR #219, commit `ec46711f10783c4ef7d98d872c93f46e2ccd0e2f`, deployment [45531286788](https://github.com/jorge2610g/Adminexpress/actions/runs/45531286788) en verde y `version.json` del dominio verificado. Pasaron dos pruebas de widgets (borrador/calendario) y tres de navegación; análisis sin errores. QA con sesión Preview pendiente del propietario.

## 2026-11-25 · Banners publicitarios — vista y editor alineados con maqueta

- La lista de Admin usa filtros de Posición/Estado y una tabla con miniatura, título, posición, prioridad, switch Activo, impresiones, clics, CTR y menú Editar/Ver estadísticas/Eliminar.
- El editor sigue el orden de la referencia: título y descripción, posición/prioridad, preview y carga de imagen, URL, duración, fechas y estado activo. Los datos de anunciante/pago quedan agrupados en un bloque interno opcional.
- Las migraciones `20261125011240_express_ads_driver_placements_and_metrics.sql` y `20261125012608_admin_landing_banner_delete_v1.sql` están aplicadas al esquema Supabase compartido. No modifican banners existentes ni activan campañas.
- **Publicado:** PR #218, commit `5bbbeb6fe80832e9304c46985ce6916f6a0644ee`, deployment [45526993055](https://github.com/jorge2610g/Adminexpress/actions/runs/45526993055) en verde. Verificados `version.json` y bootstrap en la web canónica. Análisis sin errores, pruebas de navegación 3/3 y checks oficiales aprobados. La suite completa local conserva 9 fallos también reproducidos en la base anterior (Beneficios/Clientes/exportación/verificación). QA visual con sesión Preview pendiente del propietario.

## 2026-11-24 · Presentación de Clientes, Conductores y Soporte

- Conductores y Clientes reciben encabezados y métricas propias, filtros de estado y listados tabulares adaptables al ancho. Clientes muestra viajes completados, rating, saldo, estado de push y cuenta; las consultas se limitan al canal y zona elegidos.
- Soporte ahora tiene entrada lateral independiente, bandeja de conversaciones y filtro Todos / Clientes / Conductores. Notificaciones push, Avisos y En directo permanecen juntos en su sección.
- Nueva migración de solo lectura en Expressdelivery `20261124155000_admin_customer_list_dashboard.sql`; aplicada a Supabase (registro `20261124234041`). La interfaz requiere esos RPC para los resúmenes y la lista de clientes.
- **Estado:** código en PR #216; CI en ejecución. La web aún no está publicada y no se afirma QA visual en navegador.

## 2026-11-24 · Beneficios Express — trabajo preparado

- La pantalla de Beneficios Express se ajustó a las referencias de Retos, Cupones/Reglas, Fidelidad, Referidos y Grupos MLM. Delivery tiene su propio público y mínimo de pedido; los cupones permiten financiar el descuento desde Empresa, Conductor o ambos al 50 %.
- La implementación compartida de Express incorpora inscripción explícita a retos, verificación de exclusividad/compatibilidad, progreso por viajes pagados, recompensas sin comisión y referidos de conductores por viajes. Las migraciones coordinadas están en `Expressdelivery/supabase/migrations/20261124151000` a `20261124154000`.
- Migraciones `benefits_delivery_coupon_funding`, `benefit_driver_commission_free_credits`, `benefit_referral_trip_rewards` y `benefit_driver_challenge_enrollment` aplicadas a Supabase el 2026-11-24 (registros `20261124234037`–`20261124234040`). No se activó ningún programa.
- **Estado:** código en PR #216 (Adminexpress) y PR #515 (Expressdelivery), checks en ejecución; las webs aún no están publicadas. QA visual y E2E con cuenta Preview pendientes.

## 2026-10-21 · Builds Admin prepara la candidata Android unificada 1.6.3+142

- Corrige la tarjeta de Builds que seguía fijada en 1.6.2/build 140 y ofrecía una solicitud separada AAB-only build 141. El panel ahora permite crear solo la candidata oficial APK+AAB 1.6.3+142 mediante `admin_queue_single_app_candidate`, valida que Google Play indique el siguiente código 142 y muestra el UUID devuelto.
- Tras encolar, muestra la rama 142, la frase exacta `AUTORIZO APK+AAB PRUEBAS INTERNAS` y un acceso al workflow `Build Express Android`. La persona administradora autoriza ahí el workflow; la misma ejecución genera APK descargable y sube el AAB a Internal. Producción sigue separada y usa, tras QA/aprobación, el mismo AAB sin recompilar.
- La función RPC ya existente mantiene `is_admin()` en el backend. No se crea una RPC nueva, no se cambia esquema ni permisos, no se despacha GitHub desde el navegador, y no se modifica Producción/Play desde este panel.
- Se retiró de la interfaz el flujo que creaba directamente `artifact_type='aab'`; no se borran los trabajos AAB históricos. Prueba de contrato actualizada en `test/admin_android_queue_owner_approval_test.dart`.
- Verificación: `flutter test --no-pub test/admin_android_queue_owner_approval_test.dart` pasó (1/1). `flutter analyze --no-pub` en los dos archivos no detecta errores; reporta dos infos preexistentes de concatenación de strings en `lib/admin_single_app_release.dart:888-889`. `git diff --check` pasó. No se hizo QA visual/E2E ni despliegue.

## 2026-10-14 · Auditoría documental de módulos Admin y división en cuatro apps

- Documento `docs/EXPRESS_FOUR_APPS_CODE_AUDIT_20261014.md`: inventario de archivos Admin para comercios, demos, pedidos, logística, liquidaciones, permisos, Builder; quién conserva qué y contratos con Principal/Restaurante/Repartidor.
- Decisión definitiva: Principal conserva cinco recorridos y solo extrajo las nuevas ofertas comerciales del conductor (Expressdelivery PR #235 fusionada). Las apps independientes Repartidor/Restaurante **aún no funcionan**; no quitar soporte administrativo ni RPC legacy.
- Se distinguen hechos/PR fusionadas, propuesta UI de cliente en Expressdelivery PR #234 pendiente, mockup simulado y pruebas reales faltantes. Se conserva Preview/Producción aislado.
- Esta entrada y enlaces son **solo documentación**: ninguna zona, flag, pago, usuario, permiso, API, app móvil, despliegue o firma cambia.

## 2026-10-14 · Autorizaciones unificadas, capacidad heredada y publicación central
- PR #95 fusionado tras validación Flutter Web y acceso central: «Servicios autorizados» aparece una sola vez en la ficha y los tamaños Moto/Auto/Carga quedan dentro del mismo bloque, con alerta de falta de permisos por vehículo.
- Se aclara la jerarquía de capacidad: autorizar Auto incluye paquetes Moto; autorizar solo Moto nunca incluye Auto. El backend compartido se corrigió mediante Expressdelivery PR #229 y migración `parcel_grant_capacity_inheritance_20261014`, con pruebas aprobadas.
- **No se otorgan permisos automáticamente ni se activan zonas o nuevos servicios.** Si el conductor está aprobado para Envíos pero no tiene ningún grant compatible, seguirá sin ofertas hasta que se habilite desde su ficha.
- Publicación del panel central mediante workflow canónico y marcador obligatorio, sin crear una segunda web ni APK.

## 2026-10-14 · Ficha de conductor sin controles duplicados; Envíos Producción
- Corregida doble inclusión de **Servicios autorizados al conductor** y **Envíos permitidos por vehículo**. Cada sección se ve una sola vez; los permisos guardados no se modifican.
- La ficha permite leer y guardar grants Moto/Auto/Carga en el entorno que corresponda, sin fijar Preview. El RPC sigue siendo de administrador, con verificación del entorno y capacidad real del vehículo; depende de la migración coordinada en Expressdelivery.
- La casilla única «Servicios para pasajeros» sincroniza `driver_visible` de `parcel` y `delivery` con el estado de Envíos para esa zona. No crea autorización personal ni concede servicio a conductores no aprobados.
- Regresiones `test/admin_single_driver_permissions_test.dart` y `test/admin_zone_passenger_services_test.dart`. Respaldo `backup/before-driver-parcel-grants-editor-20261014`.

## 2026-10-14 · Un solo flujo para servicios de pasajeros por zona
- En Zonas de operación, el editor ofrece un único grupo de selección: Viajes, Envíos y Market. Se retiraron los selectores redundantes de modo de aterrizaje, servicio predeterminado y orden numérico. El orden queda fijo (Viajes, Envíos, Market) y el modo de inicio se guarda como `auto`.
- Al guardar, la misma operación sincroniza la visibilidad de pasajeros con el catálogo zonal por canal. Para Envíos actualiza tanto la clave del motor `parcel` como la clave `delivery` usada por la portada. Mantiene sin cambio autorizaciones de conductor, tarifas, reglas de ofertas, programación y métodos de pago. Una categoría de Taxi oculta permanece oculta; si ninguna está visible, usa una categoría disponible apropiada a CL/BO.
- Market requiere comercios activos y visibles en ese entorno y conserva el filtro zonal, aun con el módulo global habilitado. Se quitaron sus interruptores globales duplicados del editor de contenido Market.
- 0 servicios: no guardar. 1: entrada directa al único servicio. 2–3: portada. Cambios aislados en Preview mediante `admin_environment_config` y en Producción mediante RPC protegido.
- **No se cambiaron los flags comerciales de Producción ni se activaron Envíos/Market durante este desarrollo.** Respaldo `backup/before-unified-zone-services-20261014`. Regresión: `test/admin_zone_passenger_services_test.dart`.

## 2026-10-13 · Conductor document and service approvals
- Repaired missing widget in existing driver edit dialog: "Servicios autorizados al conductor" now visibly renders inside the conductor sheet instead of being an unreachable private helper.
- Driver work services ride/parcel/market keep individual pending/approved/rejected states and channel-scoped RPCs. No auto-approval.
- The shared Supabase country-from-zone normalization fixes identity document save, allowing the admin detail RPC to show saved evidence to authorized reviewers after the driver submits.
- QA required: open individual Preview and Production drivers, confirm independent service approvals, verify manual identity photos and per-photo review states; no cross-environment reads.
- Publication pending build and validation.

## 2026-10-13 · Publicación de panel central con Delivery unificado

- PR #86 fusionado en el único Adminexpress: comercios, pedidos, logística, liquidaciones y selección de servicios por zona.
- Deploy explícito en el dominio canónico `https://admin.expressviajes.online/`, **sin crear Admin Preview** y sin generar APK.
- Acceso Preview/Producción separado por identidad en Supabase; no activar Delivery para cuentas reales durante QA.
- La selección de uno a tres servicios requiere que la función de visibilidad del backend y la Web de Express queden actualizadas, verificadas en el PR #199.

## 2026-10-12 · Campeonato Express web

- Nueva página de conductor desde Mi perfil con Inicio, Top 10 y Premios; ranking real de viajes completados por zona/servicio y período.
- Administración de campañas, fechas, duración, premio 1/2/3, estado y reglas en Adminexpress.
- RPCs seguros, entorno fijo por cuenta y tabla con RLS; sin pagos automáticos ni cambios en Android.
- Respaldo: `backup/before-express-driver-championship-20261012`.
- Guía: `docs/CAMPEONATO_EXPRESS_20261012.md`.

## 2026-10-12 · Aumentos rápidos del conductor por ciudad y servicio

- Tres botones de contraoferta configurables en Adminexpress → Tarifas por zona, con regla general de ciudad y sobreescritura por servicio.
- Predeterminados CLP: +250/+500/+750; BOB: +1/+2/+3. La misma consulta del conductor incorpora incrementos de cada solicitud mediante RPC v4; no hay sondeo adicional.
- Mantiene importes persistidos, redondeo por solicitud, límites BOB, aislamiento Preview/Producción y permiso superadmin.
- Backup: `backup/before-driver-quick-offers-by-zone-service-20261012`.
- QA y liberación: `docs/DRIVER_QUICK_OFFER_STEPS_2026-10-12.md`.

## 2026-10-12 · Redondeo real de tarifas por moneda (rama en QA)

- Nueva política por moneda y canal (centavos / 0,50 / entero), sin modificar tarifas históricas.
- Cotizaciones y persistencia autoritativas para solicitudes, ofertas, viajes y entregas; ingresos brutos usan los valores almacenados.
- Selector en Adminexpress → Tarifas por zona; Preview y Producción usan la misma web, con configuración aislada.
- Respaldo: `backup/before-currency-rounding-20261012`. Rama: `feat/currency-fare-rounding-20261012`.
- **Pendiente:** migración Supabase, CI, QA funcional en cuentas Preview y deploy real. No afirmar publicado hasta verificaciones.
- Guía: `docs/CURRENCY_FARE_ROUNDING_2026-10-12.md`.

## 2026-10-11 — Migración de licencia aplicada; panel aún en QA

**Estado actualizado 2026-10-11:** el propietario autorizó aplicar la migración de licencia al Supabase compartido. Se ejecutó correctamente mediante Supabase y quedó registrada como versión `20261012021954`, nombre `driver_license_individual_evidence_review`. La función `admin_driver_license_review_part` y el trigger `trg_driver_license_part_states` existen; `anon` no tiene ejecución. La licencia existente de Producción mantiene estado `verified`. **No hay licencias de Preview registradas para QA E2E; la UI aún no está fusionada ni desplegada.** Conservar las ramas PR en borrador y exigir validación Preview antes de publicar la interfaz. La migración compartida es aditiva, no equivale a aprobación del flujo ni a publicación web.

---

## 2026-10-11 — QA pendiente: visor interno y licencia por fotografía

- Se sustituyó la apertura de URL externas por un visor modal dentro de la ficha del conductor, con zoom y URL privada firmada temporalmente.
- La licencia ahora presenta tarjetas de **Frente** y **Reverso** con aprobar/rechazar/reabrir independientes y estados verde, rojo y naranja; documentos heredados conservan el estado original.
- Requiere el RPC nuevo y trigger versionado en `Expressdelivery` (migración `20261012021954_driver_license_individual_evidence_review.sql`); no desplegar UI antes del backend. Sin mutación de Supabase en esta rama.
- Código único Preview/Producción en panel central; QA del entorno/rol y CI por ejecutar; no fusionado ni publicado.
- Respaldo `backup/before-license-photo-review-20261011`, rama `fix/license-photo-review-inline-20261011`.
- Especificación: `docs/DRIVER_LICENSE_INLINE_REVIEW_2026-10-11.md`.

---

## 2026-10-11 — Publicación web de revisión individual de documentos

- Se publica la ficha del conductor con aprobación/rechazo individual de frente, reverso, fotografía facial y foto de perfil.
- Esta publicación mantiene un único Adminexpress central y separa Preview/Producción por la cuenta autenticada.
- Backend compartido: migración de corrección individual ya aplicada antes de la publicación.

---

## 2026-10-11 — Revisión individual de evidencias del conductor

- La ficha del conductor deja de tratar el carné manual como un único bloque.
- Frente, reverso, fotografía facial y foto de perfil se aprueban/rechazan por separado.
- Rechazar una evidencia exige motivo y conserva todas las demás evidencias aprobadas.
- La ficha usa `admin_driver_kyc_bolivia_manual_review_part` para la revisión individual.
- Licencia y otros documentos adicionales continúan revisándose como documentos independientes.
- El mismo panel y la misma lógica se usan para Preview/Producción; cambia solamente el canal de datos de la cuenta.

---

# CHANGELOG ACTIVO

## 2026-10-26 · Una configuración y filtros por cuenta

- Adminexpress mantiene un solo panel y una configuración compartida de zonas, servicios, cobertura, tarifas y disponibilidad de Marketplace.
- Dashboard y secciones operativas consultan los registros de Prueba o Producción con un filtro propio; cuentas QA y conductores aparecen por su entorno asignado por el backend, no por patrones de nombre/correo.
- Los ajustes compartidos se leen de las tablas canónicas; las operaciones financieras conservan su canal y las credenciales de proveedores no se mezclan.
- La migración coordinada está en `Expressdelivery/supabase/migrations/20261026032432_unified_user_environment_admin_filters.sql`.

## 2026-10-23 · Navegación del módulo Deudas y ajustes

- Se corrige la lista del grupo Finanzas para mostrar «Deudas y ajustes», que ya estaba asociado al permiso `payments` pero faltaba en la navegación lateral.
- Regresión añadida para confirmar que el módulo aparece bajo Finanzas. PR #120 fusionado y publicado en la web canónica.

## 2026-10-23 · Débitos administrativos pueden crear deuda

- El RPC `admin_finance_adjust_wallet_v1` ya no rechaza un débito porque el saldo final quede negativo ni porque el saldo del espejo histórico cruce cero. La diferencia queda como saldo deudor en los libros zonal e histórico.
- Se mantiene sincronización del movimiento, actor, zona, canal, moneda, motivo e idempotency key en una sola transacción. El saldo negativo se ve en el listado y en la auditoría; los créditos posteriores lo reducen.
- La interfaz avisa que un descuento puede crear deuda y confirma explícitamente cuando queda saldo deudor; la auditoría distingue deuda aumentada/reducida/saldada.
- Migración `admin_finance_allow_debit_wallet` aplicada al Supabase oficial como versión `20261023183207`; PR #121 integrado y despliegue canónico verificado con commit `09a38b1e89a910afa5dadbad172e5ef2a7865626`.
- El listado de pasajeros/conductores y los historiales muestran y permiten buscar por correo. La RPC obtiene `auth.users.email` solo después de validar rol, módulo, zona y entorno. Migración aplicada como `20261023183433`.
- No se hicieron débitos de prueba sobre cuentas reales.

## 2026-10-23 — Deudas y ajustes financieros por zona (publicado)

- Se añade al panel un apartado para consultar deudas de cancelación de pasajeros y conductores, liquidarlas manualmente y asignar/descontar saldo de billetera con motivo obligatorio.
- Las operaciones usan RPCs protegidos, derivan canal y zona de la identidad autenticada, separan Preview/Producción y registran actor, zona, motivo y saldos cuando aplica.
- Migración `20261023173108_admin_zonal_debt_management_20261023` aplicada; PR #119 integrado y desplegado en `admin.expressviajes.online`. La verificación de despliegue confirmó el commit `567e0731e76ac9cde1b2222cb60192221e4acb0` y el modo `account_scoped`.
- La prueba de navegación en Preview detectó que faltaba listar el módulo en el grupo Finanzas; el arreglo está en curso. No se hicieron liquidaciones ni ajustes financieros reales.
- Especificación: `docs/DEUDAS_ADMIN_ZONAL_2026-10-23.md`.

> **Regla de lectura:** la entrada más reciente define la arquitectura vigente. Entradas anteriores se conservan como historial de decisiones y no deben usarse para restaurar comportamientos retirados.

## 2026-10-11 — Operación en vivo interactiva

- Los conductores ahora pueden aparecer en el mapa usando su última ubicación conocida.
- Estados visuales: disponible, en línea sin señal, en viaje y desconectado.
- Clic en marcador de conductor abre ficha flotante con datos operativos y última actualización de ubicación.
- Los viajes activos de la pestaña lateral son seleccionables.
- Seleccionar un viaje limpia la vista general y muestra únicamente A, B, conductor, pasajero y el recorrido de ese viaje.
- El recorrido usa OSRM con fallback A→B; no bloquea el mapa si el proveedor no responde.
- Deselect / **Mostrar todo** / cambio a Conductores restaura la vista general.
- Backend: `admin_driver_list_v3` se amplía de forma aditiva con latitud, longitud, heading y `location_updated_at`.
- La migración se aplicó al Supabase compartido y conserva el aislamiento por canal/zona.
- Paridad: `feat/live-ops-interactions-20261011` y `preview/live-ops-interactions-20261011` usan el mismo código.
- Pendiente siguiente etapa: desde Dashboard > Actividad reciente, acción **Ver viaje** debe navegar al viaje seleccionado.
- Documento: `docs/LIVE_OPERATIONS_INTERACTION_2026-10-11.md`.

---

## 2026-10-11 — Regla obligatoria de paridad Preview / Producción

- Todo cambio no visual de flujo, backend, permisos, RPC, SQL, configuración o comportamiento debe quedar funcionando también en Preview antes de merge.
- El código sigue siendo único y compartido; Preview y Producción no vuelven a tener implementaciones separadas.
- Para cambios funcionales/backend se crea una rama temporal `preview/<slug>` para validar el mismo código con datos Preview.
- Si QA detecta fallos, la corrección se hace en la rama principal del cambio y la rama Preview se sincroniza al mismo commit.
- No se permite “Producción ahora y Preview después” salvo excepción explícita del propietario.
- Los cambios visuales puros quedan exentos si no alteran flujo, consultas, permisos, estados ni acciones.
- Se añadió checklist de PR en `.github/PULL_REQUEST_TEMPLATE.md`.
- Regla completa: `docs/PREVIEW_PRODUCTION_PARITY_RULE.md`.

---

## 2026-10-11 — Adminexpress central por usuario, rol, zona y permisos

- Se retiró la arquitectura de dos páginas administrativas separadas.
- URL canónica única: `https://admin.expressviajes.online/`.
- `/preview/` queda como redirección de compatibilidad; ya no contiene otro bundle Flutter.
- Preview/Producción se determina por la cuenta autenticada mediante `admin_current_runtime_environment()` y `admin_access_context()`.
- `admin_users.allowed_modules` permite limitar módulos por usuario.
- `admin_users.zone_id` y el rol permiten operadores por ciudad/zona dentro del mismo panel.
- `admin_set_panel_access_v2` asigna entorno, rol, zona y módulos.
- Se retiró `ADMIN_ENV` como frontera web, `_previewScopedModules`, el selector manual de entorno y el mecanismo `PREVIEW_AUTHORIZED`.
- La verificación de identidad/documentos se consolida en la ficha del conductor; no debe volver a existir navegación lateral duplicada.
- `Deploy Adminexpress Central` construye un solo bundle raíz.
- Claude/Cloud, ChatGPT, Codex y otras IAs autorizadas pueden programar y editar todo el repositorio dentro de sus permisos técnicos; ver `docs/AI_AGENT_POLICY.md`.
- Se versionaron las migraciones `20261011210000_admin_runtime_environment_by_identity.sql` y `20261011211000_single_admin_access_scope.sql`.
- Respaldo previo: `backup/main-before-single-admin-by-user-20261011`.

---

## 2026-10-10 — Google OAuth de Preview retornaba a la web de pasajeros

- Vídeo de QA: seleccionar Google en `/preview/` termina en `https://expressviajes.online/` en vez del panel. No se confirmó ingreso administrativo; no retirar permisos del administrador anterior.
- Se fijó el `redirectTo` a la URL exacta `https://admin.expressviajes.online/preview/` en el cliente Preview, con guard CI. El código anterior usaba `Uri.base`.
- Queda **pendiente** validar/agregar esa URL exacta en Supabase principal **Authentication > URL Configuration > Redirect URLs**; el conector disponible no administra esa configuración. No tocar la Site URL global ni borrar retornos de la app de pasajeros.
- No cambiar claves, permisos, identidad ni desplegar Producción.
- Procedimiento en `docs/ADMIN_PREVIEW_GOOGLE_OAUTH_CALLBACK_2026-10-10.md`.

---

## 2026-10-09 — Sesiones independientes y acceso administrativo por canal

- Se detectó que las dos rutas del panel `/` (Producción) y
  `/preview/` compartían la sesión del mismo Supabase almacenada por
  origen en el navegador. Esto podía intercambiar sesiones al cambiar
  de panel o cerrar sesión.
- Solo **Preview** utiliza una nueva clave de sesión local; **Producción**
  conserva el almacenamiento original de Supabase para no desconectar
  administradores activos.
- El login por correo/contraseña, OAuth y la validación de sesiones
  restauradas consultan en servidor `admin_environment_allowed` para
  el canal fijo compilado. Las credenciales administrativas no permitidas
  para ese canal se rechazan antes de abrir la interfaz.
- No se rotó clave publishable/service-role ni se cambió Auth o
  `admin_users`. El usuario principal sigue con los permisos actuales
  hasta que exista una segunda identidad QA verificada; bloquearlo
  antes dejaría a Preview sin administrador.
- Procedimiento para invitar cuenta administrativa QA-only y recién
  entonces quitar permiso Preview al administrador principal:
  `docs/ADMIN_AUTH_SESSION_SEPARATION_2026-10-09.md`.
- **Todavía no hay aislamiento completo:** RPC legacy sin canal pueden
  autorizar operaciones en Producción a un usuario QA-only si solo
  hacen `is_admin()`; issue Expressdelivery #141.

---

## 2026-10-09 — Tarifa por distancia exclusivamente QA en Preview

La pantalla `AdminDistanceFaresEditor` tenía una vía de escritura compartida:
`admin_distance_fare_steps_replace` con `p_channel=preview` aún borraba/insertaba registros reales de `zone_distance_fare_steps`, pese a mostrar un canal QA. Se corrigió sin alterar el flujo de Producción:

- **Preview** lee/escribe solamente `admin_environment_config` mediante `AdminEnvironmentStore.previewGet/previewUpsert`, módulo `zone_distance_fare_steps`, clave determinística `zone_id::service_key`.
- **Producción** conserva exactamente sus RPC históricas `admin_distance_fare_steps_get` y `admin_distance_fare_steps_replace`.
- En Preview sin registros QA, se muestra la lista vacía (no se importan ni reutilizan precios reales); al guardar, sólo se registra la simulación.
- Los mensajes de confirmación distinguen Preview de Producción. CI verifica ambas rutas y analiza la pantalla.
- **No se hizo migración de datos**, ni se modificaron precios de viajes reales. Es una mejora de seguridad de UI; debe complementarse con denegación SQL de `p_channel=preview` y vigilancia de funciones heredadas sin canal.

---

## 2026-10-09 — Descartar canales administrativos inválidos de forma segura

- `AdminEnvironmentStore` conserva la misma interfaz pública (constructor `const`, getters `isPreview/isProduction`). Para valores válidos `preview` y `production`, el comportamiento no cambia.
- Si se introduce un canal inválido, ambos getters lanzan `StateError` también en compilaciones de lanzamiento. Antes `isProduction => !isPreview` interpretaba cualquier error tipográfico como Producción. Ahora se bloquea.
- Pruebas Flutter y CI verifican este comportamiento. No se cambian RPC, tablas, firmware, pagos ni artefactos Android. El guard en el cliente no sustituye autorización backend.
- Modo de despliegue: preservar el sitio raíz byte a byte mediante `[deploy-preview-only]`; ver `docs/QA_PREVIEW_PRODUCTION_ACCEPTANCE_2026-10-09.md`.

---

## 2026-10-09 — Corrección segura de publicación exclusiva de Preview (rama PR #51)

- La prueba desde una rama de trabajo generó un artefacto válido y conservó bytes de Producción, pero GitHub Pages bloqueó el job final por su entorno protegido. Se conserva la protección de GitHub Pages; **no** se abre a todas las ramas.
- La vía existente de actualización Preview desde `main` se activa exclusivamente con el mensaje de merge `[deploy-preview-only]`. El build y el despliegue de Producción quedan omitidos; la compilación de QA usa ese mismo SHA de merge.
- El workflow utiliza el último artefacto Prod probado contra el sitio real, run `37969274447` (SHA `30e60582a337be3911671742d780b240793497df`), y verifica la identidad **byte por byte** antes de preparar Preview. Si cambia Producción o falla algún hash, se aborta.
- Tras la publicación, comprueba `version.json` de ambos sitios: Preview debe mostrar el SHA publicado y Producción el SHA estable anterior. No modifica Supabase, APK, AAB, Google Play ni el sistema de pagos.
- Guía de aceptación y reversión: `docs/QA_PREVIEW_PRODUCTION_ACCEPTANCE_2026-10-09.md`.
- **Aún NO equivale a certificar aislamiento de todas las RPC administrativas** ni permite promociones de datos de prueba a Producción.

---

## 2026-10-09 — Prueba Preview-only de Pages, sin publicación

- Se ensayó `Deploy Adminexpress Web to GitHub Pages` en rama QA, run `37990890621`, fuente exacta `a8a12585181d484d4767c03cb4aaed64c314a50e`.
- El job `build` de Producción quedó **SKIPPED**. El job `preview_only` pasó: validó SHA QA, descargó artefacto de Producción, comparó bytes de la URL real con la copia, compiló Preview y confirmó el manifiesto SHA256 de todos los archivos no Preview.
- El job final `deploy` terminó en **FAILURE antes de ejecutar pasos**. No existe evidencia de publicación de la nueva Preview: considerar la URL en su estado anterior. No interpretar el artefacto compilado como versión publicada.
- El artefacto `github-pages` QA de ese run está guardado en Actions (ID `11644663644`), pero **no** se autorizó publicarlo por otra vía.
- Se restauró exactamente `.github/workflows/deploy-web.yml` desde `main` al terminar el ensayo; no quedó el trigger de push QA ni la alteración temporal de deploy en la PR.
- Supabase principal se consultó solo con `SELECT` después del ensayo: 0 países QA, 2 zonas QA shadow, 5 cuentas Preview, 6 Producción; el servidor todavía tiene un superadministrador de doble permiso.
- Ninguna migración / Edge Function / tabla / pago / Google Play se ha modificado en este ensayo. La separación backend total sigue pendiente; P0 documentado en Expressdelivery issue #141.

---

## 2026-10-09 — Preparación explícita de países QA (Preview solamente)

El panel de países dispone de **Preparar países QA** exclusivamente cuando `ADMIN_ENV=preview`. Bajo confirmación, consulta únicamente datos públicos básicos de referencia (nombre, ISO país, moneda y prefijo) y los guarda en el almacenamiento `admin_environment_config` con módulo `service_countries`. Los nuevos registros QA quedan con `active=false` y `driver_registration_enabled=false` por defecto; **nunca llama al RPC de escritura real `admin_upsert_country_coverage_v2`**. Respeta QA existente y omite países repetidos. No se ha pulsado el botón, sembrado datos, ni desplegado la rama. CI valida las guardias.

---

## 2026-10-09 — Registro automático de cambios de cada PR administrativa (QA, sin despliegue)

- CI nuevo `.github/workflows/release-change-inventory.yml`: corre en **toda PR hacia main** y verifica SHA de base, cabeza, commit de prueba y árbol Git; adjunta inventario de archivos con hashes SHA-256 y riesgo.
- Script y pruebas en `.github/scripts/release_change_manifest.py` y `.github/scripts/test_release_change_manifest.py`.
- Esta revisión ayuda a saber exactamente qué código cambiaría; NO comprueba por sí sola la seguridad de permisos Supabase, equivalencia de datos ni ausencia de bugs.
- Los cambios permanecen en PR #51 como borrador. No se fusionó ni se desplegó Producción.

---

## 2026-10-09 — Corrección QA de configuración por canal (EN PR, no desplegado)

- Rama: `fix/preview-shared-config-isolation-20261009` desde main `30e60582a337be3911671742d780b240793497df`.
- Los editores Zonas, Seguridad geográfica, Servicios, Tarifas y Ajustes ya no fuerzan el entorno Production al abrirse desde Preview.
- La edición de métodos de pago por zona respeta `channel`; la cobertura QA recupera/guarda sus puntos poligonales en shadow.
- Adicionalmente, `AdminCountryCoveragePage` y `AdminDriverDocumentRequirementsPanel` dejan de forzar Production al listar, guardar o eliminar; Preview utiliza `AdminEnvironmentStore(widget.channel)` y su shadow QA. La comprobación CI ahora bloquea explícitamente esta regresión.
- El CI del panel valida que esos editores no vuelvan a usar configuración Production fija.
- **Sin cambios en main, Supabase, Android, firmas ni publicaciones.** Validación Flutter/QA pendiente antes de merge.
- **Bloqueador de seguridad:** la RPC backend `admin_zone_coverage_save` sigue pudiendo modificar configuración real incluso con `p_channel=preview`. Debe impedirse desde backend antes de activar pruebas completas.
- Documento: `docs/admin-preview-production.md`.

---

## 2026-10-09 — Admin Preview usa Supabase principal con datos QA aislados
- `/` y `/preview/` se conservan como dos páginas distintas.
- Ambas comparten Supabase `zgpijrznvaskgcmauwxx`; `ADMIN_ENV` fija canales `production` y `preview`.
- Se elimina del cliente web la referencia al proyecto Supabase secundario; el proyecto no se borra.
- Restaurado `admin_environment_config` para configuración Preview; consultas/acciones QA solo en `p_channel='preview'`.
- En Preview se bloquean preventivamente módulos que usan RPCs sin aislamiento por canal (pagos, marketplace, Builds, etc.).
- La primera publicación debe ser solo de `/preview/` con hash/bytes invariables en raíz Producción.

---

## Arquitectura vigente — 2026-10-09: dos bases y dos paneles web
- **Producción:** sitio raíz, proyecto Supabase `zgpijrznvaskgcmauwxx`.
- **Preview:** sitio `/preview/`, proyecto Supabase `xbphilqezmwfjfpdbwad`.
- Mismo código y navegación, pero compilaciones Flutter independientes; se suprimió el selector Prueba/Producción dentro de cada sitio.
- Cada proyecto físico mantiene su canal RPC: `preview` en Supabase Preview y `production` en Supabase Producción; el selector interno se eliminó.
- Login, sesión, permisos RLS, documentos, Storage y revisiones son independientes por proyecto. El panel Preview exige una cuenta de administrador autorizada **en Preview**, sin heredar permisos de Producción.
- Preview no habilita la promoción/publicación de Android; `productionAccess` se desactiva para Builds allí.
- Los registros antiguos de QA en Producción NO se migran ni borran automáticamente. No se han cambiado registros reales.
- Las instrucciones históricas sobre `admin_environment_config` describen el **modelo antiguo**, que no se utiliza en los dos despliegues nuevos.
- **Antes de publicar:** validar `flutter analyze`, ambos `flutter build web`, acceso Admin en cada proyecto y rechazo/corrección de selfie exclusivamente en Preview.

---

## 2026-10-08 — Builds, Auditoría y Reportes no tienen modo de entorno

- Eliminado el selector Prueba/Producción y el filtro obligatorio país/zona
  **solo** para los módulos globales Builds (12), Auditoría (14) y Reportes (10).
- Reportes muestra dos grupos visibles simultáneamente: resultados reales
  y métricas QA, sin combinar los datos en un único total engañoso.
- Auditoría reúne las acciones autorizadas en una sola cronología con
  origen REAL/QA por registro, manteniendo la comprobación de permisos RPC.
- Builds mantiene el control de publicación únicamente para quienes poseen
  `allow_production`; ya no depende del selector global para habilitarlo.
- Los demás módulos conservan el aislamiento hard de Preview/Producción,
  y los requisitos de zona que protegen operaciones de clientes.
- Respaldo de código: `backup/admin-global-modules-before-20261008`.
- Los workflows del panel verifican explícitamente la regresión y ejecutan
  `flutter analyze` y `flutter build web --release` antes del despliegue.

---

## 2026-10-07 — Documentos conductor separados por entorno

- `AdminDriverDocumentRequirementsPanel` ahora respeta `channel`.
- Producción lee/escribe `driver_document_requirements` reales.
- Prueba lee/escribe `admin_environment_config.driver_document_requirements` y ya no toca Producción.
- Edición, creación y borrado Preview usan `AdminEnvironmentStore`.
- CI ahora también valida PRs hacia `main` y exige que este módulo mantenga persistencia separada por entorno.
- Política vigente: BO = Carné activo / Licencia inactiva; CL = Cédula + Licencia activas.

---

## 2026-10-07 — Runtime Scope Admin · separación dura Prueba / Producción

- Adminexpress mantiene **una sola UI**, pero ahora el selector superior crea un workspace de datos independiente por entorno;
- al cambiar Prueba ↔ Producción se destruye el subárbol Stateful del entorno anterior y se descartan futures/cachés visuales para impedir datos residuales;
- entrar a Producción requiere confirmación explícita y el backend informa si la cuenta Admin tiene acceso a Preview/Producción;
- `admin_users` incorpora permisos separados `allow_preview` / `allow_production`; los monitores de zona permanecen fijados a Producción;
- país/zona en Prueba se cargan desde `admin_environment_config.service_zones`, no desde la configuración real de Producción;
- fichas de usuarios/conductores/viajes y acciones sensibles usan RPC v2 con `p_channel` y el backend bloquea un registro cuyo runtime pertenece al otro entorno;
- Entornos de prueba no carga ni muestra grupos QA cuando el selector está en Producción;
- App Builder filtra historial/acciones según entorno activo: Preview en Prueba y candidatos/releases reales en Producción;
- Supabase autoritativo: `admin_environment_allowed`, `admin_assert_environment`, `admin_assert_target_environment` y wrappers scoped;
- auditoría v2 resuelve el entorno de acciones legacy por cuenta objetivo para no mezclar eventos Preview en la vista de Producción.

---

## 2026-10-06 — Ventana flotante de ofertas — implementada

- Configuración → Seguridad incorpora **Permitir ventanas flotantes de ofertas**;
- la misma UI respeta el selector Preview/Producción;
- Preview persiste en `admin_environment_config` y queda ON para validar Express +155;
- Producción persiste mediante RPC administrativa y queda OFF por defecto;
- Admin jamás concede el permiso Android del conductor;
- validación de separación Preview/Producción, `flutter analyze` y build web: SUCCESS;
- despliegue AdminExpress: SUCCESS.

---

## 2026-10-06 — Ventana flotante de ofertas — requisito

- documentado switch Admin **Permitir ventanas flotantes de ofertas**;
- debe respetar selector Prueba/Producción y persistencia separada;
- Admin solo habilita la capacidad: no concede el permiso Android;
- el conductor mantiene decisión local y voluntaria por dispositivo;
- clave sugerida: `driver_floating_offer_enabled`;
- alcance exclusivo: ofertas reales para conductor conectado;
- documento: `docs/FLOATING_DRIVER_OFFERS_ADMIN.md`;
- estado: **IMPLEMENTADO**; Preview ON para QA de +155 y Producción OFF por defecto.

- se documenta futuro switch global **Permitir ventanas flotantes de ofertas**;
- debe respetar selector Prueba/Producción y el aislamiento de configuración;
- Admin solo habilita/disponibiliza la función: nunca concede ni fuerza el permiso Android de superposición;
- el conductor conserva un switch individual y consentimiento explícito en Android;
- con Admin OFF no se muestran overlays aunque el permiso del teléfono siga concedido;
- implementación móvil y permiso nativo se realizan en Expressdelivery;
- estado: implementado en AdminExpress; Producción móvil continúa deshabilitada.

---

# Adminexpress — Changelog activo

---

## 2026-10-05 — Países, cobertura y expansión administrable

- agregado **Países y cobertura** dentro del módulo Zonas;
- el administrador puede crear países por código ISO (CL, BO, BR, AR, etc.), moneda y estado activo/inactivo;
- cada país controla por separado registro de conductores y Didit;
- Didit puede activarse/desactivarse por país y aceptar Workflow IDs sin exponerlos en la UI una vez guardados;
- las ciudades ya no usan un país escrito libremente: deben pertenecer a un país maestro;
- cada zona tiene switch propio para habilitar/deshabilitar registro de conductores;
- un país inactivo bloquea todas sus zonas en la app aunque las ciudades sigan configuradas;
- Prueba conserva la misma UI y persiste solo en el almacenamiento shadow, sin escribir Producción.

---

## 2026-10-05 — Panel dedicado Didit

- agregado **Didit · Centro de identidad** dentro del grupo Seguridad;
- usa una sola UI y respeta el selector global Prueba/Producción;
- Prueba consulta únicamente `provider_environment=sandbox`;
- Producción consulta únicamente `provider_environment=production`;
- muestra sesiones, estados, país, workflow, documento, Face Match, liveness, scores, advertencias y tiempos;
- detalle separado **Enviado a Didit / Recibido de Didit**;
- el panel no muestra API Keys, Signing Secrets, tokens temporales ni imágenes biométricas;
- lectura protegida por la política RLS administrativa existente de `identity_verifications`.

---

## 2026-10-04 — Handoff IA, SMS y laboratorio QA Auto/Moto

- agregado `AGENTS.md` y `docs/AI_HANDOFF_2026-10-04.md` para continuidad con otra IA;
- Configuración > Seguridad incorpora switches independientes de verificación SMS para Pasajeros y Conductores, OFF por defecto;
- se mantiene una sola UI para Preview/Producción y se documenta el release gate exact SHA;
- laboratorio QA corrige `channel` Preview/Producción y moneda CLP/BOB por ciudad;
- laboratorio QA agrega selector `Mixto · Auto + Moto`, `Solo Auto` y `Solo Moto`;
- limpieza QA queda aislada por entorno;
- mensajes de error del laboratorio dejan de mostrar `[object Object]`;
- se corrigió una duplicación de `_friendlyError` que bloqueaba el build web;
- validación Preview/Producción y deploy web quedaron en SUCCESS;
- Producción Android vigente documentada como Express 1.5.87+131, SHA `45c2aff26cd27229e445461d2f129023bf6f60df`.

---

## 2026-10-03 — Multizona, filtros operativos y telemetría

- Zonas admite varios métodos de pago por ciudad, con método principal compatible con la app publicada;
- cada método puede habilitarse por separado para Viajes, Delivery, Suscripciones y Billetera;
- se agregó Región / departamento a la configuración geográfica de zonas;
- Pagos / Billetera administra métodos dinámicos por zona y filtra movimientos por Hoy, Semana, Mes o rango de fechas;
- Viajes y Delivery consultan Hoy por defecto y filtran desde backend por período;
- Usuarios puede consultarse por zona, ciudad y región/departamento sin cargar todo el historial;
- Suscripciones muestra y configura los métodos habilitados por zona y filtra pagos por período;
- Notificaciones / Avisos estima alcance antes del envío y muestra telemetría de campañas;
- Aliados y sindicatos incorpora dashboard financiero, comisiones y liquidaciones;
- Configuración avanzada deja explícito que sus interruptores de pagos son compatibilidad global para builds antiguos;
- el backend conserva los campos legados de pago para no romper la app móvil actualmente publicada.

---

## 2026-09-30 — Referencia Express Dual

- Expressdelivery adopta la referencia visual Express Dual;
- Cliente + Conductor + Delivery permanecen dentro de una sola app;
- Adminexpress continúa separado y solo web;
- ningún cambio visual de Express vuelve a introducir Admin dentro del APK;
- los APK/AAB siguen compilándose únicamente bajo solicitud desde App Builder.

---

## 2026-09-30 — Build Android solo bajo solicitud

- los pushes normales de Expressdelivery ya no generan APK/AAB;
- el build 60 automático fue cancelado;
- Android se compila únicamente cuando el administrador lo solicita desde App Builder;
- el scheduler de GitHub Actions solo procesa trabajos Android que estén en cola.

---

## 2026-09-30 — Separación definitiva y App Builder Android

- Adminexpress queda como único frontend administrativo;
- el código Admin se retiró de `Expressdelivery`;
- App Builder conectado a `build_jobs`;
- compilación Android ejecutada en GitHub Actions;
- APK + AAB generados automáticamente;
- GitHub Releases usado para distribución permanente de binarios;
- firma Android de producción persistente;
- JKS almacenado de forma privada;
- passwords de firma cifrados en Supabase Vault;
- worker protegido mediante GitHub OIDC;
- descarga de APK/AAB disponible desde el historial de builds;
- publicación de actualización separada de compilación;
- la app móvil puede consultar releases publicados mediante `latest_app_release`.

### Primer build firmado confirmado

- Express v1.5.19 · build 59;
- APK generado correctamente;
- AAB generado correctamente;
- `signing_mode=production`;
- instalación APK validada en dispositivo Android.

### Siguiente release

- Express v1.5.20 · build 60;
- incluye limpieza del repositorio Express y corrección reforzada de cancelación.
## 2026-10-23 · Deudas por ajustes administrativos

- Un descuento que lleva el saldo bajo cero crea una deuda pendiente independiente, conserva el motivo, operador, zona, entorno y movimiento contable.
- El panel lista esas deudas junto con cancelaciones y permite liquidarlas manualmente con motivo; créditos del panel y recargas verificadas reducen primero el adeudo.
- Requiere las migraciones compartidas `20261023192317_admin_adjustment_wallet_debt` y `20261023192321_enforce_admin_adjustment_debt` antes de desplegar la UI. La migración móvil/web activa los bloqueos del backend.
- Validar en Preview con una cuenta de QA y datos sintéticos antes del despliegue canónico; no probar con billeteras reales.
## 2026-10-23 · Topes zonales de deuda de billetera

- En **Deudas y ajustes**, el operador configura límites independientes para pasajero y conductor usando la moneda de la zona y el entorno de su cuenta.
- El bloqueo se aplica solo si la deuda acumulada por rol y zona supera el límite; 0 mantiene el comportamiento previo de bloquear cualquier deuda positiva. Los cambios quedan auditados y bajar el tope desconecta a conductores ociosos que queden sobre el nuevo valor.
- Backend compartido: migraciones `20261023221937_wallet_debt_threshold_settings` (panel y auditoría) y `20261023221938_enforce_wallet_debt_thresholds` (guards de solicitudes y trabajo). Aplicarlas en ese orden antes de desplegar el panel o distribuir la nueva app.
- Pruebas focalizadas: `test/admin_wallet_debt_limits_test.dart`, junto a `test/admin_zonal_debt_management_test.dart`. No editar deuda ni activar topes de Producción para una prueba QA.

## 2026-11-25 · Historial de alertas de viajes sospechosos

- Las alertas personales automáticas de integridad dejan de mezclarse con los avisos generales.
- **Viajes sospechosos → Notificaciones** muestra por conductor las alertas registradas, fecha, tipo y estado leído/no leído, con filtros y conteos.
- El RPC respeta entorno y zona de la cuenta administrativa; el estado refleja lectura dentro de la app y no confirma entrega push al dispositivo.
