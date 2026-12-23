# Maqueta completa del panel (Admin Express)

Un solo archivo, sin conexión ni datos reales: abre `proyecto/index.html`. Muestra cada pantalla en computadora y en teléfono.
Todos los nombres, montos, teléfonos y correos son inventados.

## Cómo se lee

- Las pantallas con etiqueta **«Como está hoy»** (grupos A a J) copian los textos, botones y ventanas del código actual de `lib/`.
- Las pantallas con etiqueta **«Propuesta»** (grupo P) **no existen todavía** en el panel ni en el servidor.
- «Servicios activos en la zona» quita de la propuesta los servicios apagados. «Listas: Vacías» enseña los textos sin datos.
- El botón del administrador permite ver el panel como administrador, operador de zona o aliado.

## Pantallas y de dónde salen

| Grupo | Contenido | Código (`lib/`) |
|---|---|---|
| P | Propuesta «Pedidos y viajes» | — |
| A, B | Entrada, Dashboard y Operaciones | `main.dart` y archivos `admin_*` de viajes, conductores, clientes y seguridad |
| C | Restaurantes y Delivery | `admin_marketplace*.dart`, `admin_delivery_*.dart` |
| D | Prioridad, Campeonato, Beneficios, Banners, Asesores | sus archivos `admin_*` |
| E | Pagos, Billeteras, Tarifas, Suscripciones, Deudas | `admin_distance_fares`, `admin_fare_rounding`, `admin_time_fares`, `admin_zone_cancellation_fees`, `admin_driver_quick_offers`, `admin_operator_fares`, `admin_operator_payments` y otros |
| F, G | Reportes, Auditoría, Soporte, Avisos, Tutoriales | sus archivos `admin_*` |
| H | Servicios, Zonas, Configuración, Builds, Demanda, Operadores | `admin_zone_coverage_editor`, `admin_feature_switches_card` y otros |
| I | Cuentas de prueba y Prueba de carga | sus archivos `admin_*` |
| J | Express Aliados | `partner_panel.dart` |

## La propuesta: un solo lugar para los cuatro servicios

Hoy viajes, despacho manual, pedidos de restaurante y envíos directos están en cuatro lugares, y los envíos no se pueden abrir.
«Pedidos y viajes» los junta en una lista; las mismas acciones para todos:

- **Asignar a mano**, **Reasignar**, **Liberar** (vuelve a buscar sin cancelar) y **Cancelar** con motivo.
- Al cancelar algo ya pagado pregunta si se reembolsa. «Sin reembolso» deja «Reembolsar ahora» para después. En efectivo no pregunta.
- «Por atender» junta lo que necesita a una persona: sin repartidor, local que no responde, comprobante, reembolso con problema.
- P14 enseña, acción por acción, qué existe ya y qué hay que construir.
- Un servicio apagado no se nombra, pero **sus pedidos abiertos deben seguir visibles hasta terminar**: al montarlo, no filtrarlos solo por servicio activo.

### Lo que falta en el servidor

Hoy existen `admin_trip_action_v1` (solo viajes), `admin_assign_delivery` (asignar) y `marketplace_order_set_status`.
No hay función para reasignar, liberar, cancelar o avanzar un envío o el repartidor de un pedido, ni la ficha de un envío, ni el reembolso.
Todo va en migraciones nuevas, con permiso propio, motivo, historial y aislamiento por zona y por Prueba/Producción.

### Decisiones pendientes del propietario (P15)

1. ¿Se puede reasignar después del retiro?
2. Si se cancela en efectivo y el repartidor ya pagó al local, ¿quién le devuelve el dinero?
3. ¿El operador de zona puede reembolsar o solo el administrador?
4. ¿Liberar mantiene el mismo viaje, sin decirle al pasajero que se canceló?

## Cambiar la maqueta

Se edita en `generador/`, nunca en `proyecto/index.html`:

- `propuesta.js` (P), `hoy_a.js` (A y B), `hoy_b.js` (C y D), `hoy_c.js` (E a J), `interruptores.js` (lista de funciones), `datos.js`, `piezas.js`, `marco.js`, `estilos.css`.
- `python3 -I armar.py` genera la página. Si se usa un icono nuevo: `python3 iconos.py <carpeta de Flutter>` antes (necesita `fonttools` y `brotli`).
