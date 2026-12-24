# Rediseño del panel (terminado el 2026-12-24)

> **HISTÓRICO.** Las partes 1 a 4 están hechas; el estado vigente está en `docs/START_HERE_ADMINEXPRESS.md`. Este archivo conserva cómo se organizó el trabajo.

Entrega del 2026-12-24 para la persona o IA que siga. Al terminar cada parte, actualiza este archivo; al terminar todas, muévelo a `docs/historico/`.

## Qué pidió el propietario

Pasar **todo** el grupo R de la maqueta al panel, publicarlo en la web por partes y, al final, generar **un** APK de Express Admin. El diseño ya está aprobado: no volver a pedir aprobación. **Sí se consulta antes de aplicar cualquier cambio en la base de datos.** El 2026-12-24 pidió cerrar esta sesión en la parte 2 y que otra termine el resto.

La guía es la maqueta: `docs/maquetas/flujo-panel/` (R1 a R4 y R13 a R34 en `generador/rediseno_b.js`; R5 a R12 en `generador/rediseno_a.js`). Las funciones son las mismas de hoy: no se inventa ni se pierde ningún control. Si algo cambia respecto a la maqueta, se cambia también en ella.

## Estado

| Parte | Pantallas | Estado |
|---|---|---|
| 1 | R1 a R4: menú, selector de ciudad, Inicio, barra inferior | En la web (#382) |
| 2 | R5 a R10: Conductores, ficha y Solicitudes | #383. La migración ya está aplicada |
| 3 | R11, R12: Clientes. R18 a R20: Servicios y precios, Demanda | **Falta.** El servidor de Clientes ya está |
| 4 | R13 a R17 y R21 a R32: los demás módulos | **Falta** |
| 5 | APK de Express Admin con todo | **Falta.** Autorizado para cuando estén las partes 3 y 4 |

En `lib/admin_shell.dart` los módulos ya están agrupados como en la maqueta; lo que falta es el interior de cada uno.

## Parte 3: Clientes y Servicios y precios

**Clientes (R11, R12).** La consulta ya existe y nadie la usa todavía:
- `admin_customers_board_v1(p_channel, p_zone_id, p_search, p_tab, p_limit, p_offset)` da `counts`, `rows` y `money`. Pestañas: `todos`, `frecuentes`, `nuevos`, `sin_pedir`, `sin_avisos`, `con_deuda`, `por_activar`, `suspendidos`, `bloqueados`. «Con deuda» solo si `money`.
- `admin_customer_summary_v1(p_user_id, p_channel)` da `by_service`, `last_at`, `services`, `push_active`, `balance`, `spent_month`, `coupons_used` y `movements`.

Pasos:
1. Crear `lib/admin_customers_board.dart` igual que `lib/admin_drivers_board.dart`, sobre `AdminPeopleBoard` (`lib/admin_people_board.dart`), que ya trae buscador, pestañas, columnas en computadora, filas en teléfono, exportar y «50 más».
2. En `lib/admin_panel.dart`, reemplazar la lista de clientes (sección 5) y dejar sus reglas detrás de «Ajustes», como `_openDriverSettings`.
3. Pasar `_UserEditorDialog` (`lib/admin_detail_dialogs.dart`) a pestañas: Resumen, Pedidos, Dinero, Identidad y Datos. Copiar la forma de `_DriverEditorDialog`. Para el dinero, `adjustPersonWallet` (`lib/admin_person_money.dart`).
4. Actualizar `test/admin_status_filters_contract_test.dart`, que todavía exige la lista vieja de clientes.

**Servicios y precios (R18 a R20).** Pestañas Servicios (con la calculadora «¿Cuánto cuesta un viaje de … km?»), Lugares y horarios, Demanda, Cobros y Reglas de viajes. El código de hoy está en `lib/admin_control_sections.dart`. Se quitan la simulación de demanda por ciudad y los ajustes de demanda de Prueba, porque no tienen efecto.
- **No cambiar precios ni reglas de demanda.** El propietario aún no decide: se le recomendó mirar 2 km y 10 minutos por ciudad, y falta saber si se mantiene el −10 %.
- Las etiquetas de demanda del panel están corridas: los aumentos reales son +10, +20, +35 y +50 %.

## Parte 4: los demás módulos

| Módulo | Pantallas | Contenido |
|---|---|---|
| Alertas | R13, R14 | Emergencias, Viajes sospechosos, Conductores sancionados, Sombrillas, Avisos enviados |
| Soporte | R15 | Tres columnas: chats, conversación y datos de la persona |
| Restaurantes y Súper | R16, R17 | Locales, Portada y categorías, Envío y Plus, Cortes, Ajustes; ficha del local |
| Promociones | R21, R22 | Todas, Niveles, Campeonato, Reglas |
| Asesores de ventas | R23 | Lo de hoy, con el diseño nuevo |
| Dinero | R24, R25 | Por aprobar, Movimientos, Saldos, Suscripciones, Formas de pago |
| Avisos y tutoriales | R26 | Enviar, Enviados, Programados, Reunión en vivo, Tutoriales, Redes y descarga |
| Equipo | R27 a R29 | Permisos Nada, Ver o Todo por módulo |
| Ciudades | R30 | Ciudades y Zonas de riesgo |
| Reportes | R31 | Resultados y Quién hizo qué |
| App y pruebas | R32 | Versiones, Mantenimiento, Cuentas de prueba, Prueba de carga |

**Servidor que todavía no existe** (R34; pedir permiso antes de aplicar):
- Demanda: cuántas veces subió o bajó el precio.
- Reportes: pedidos por día y por qué no se concretan.
- Equipo: Nada, Ver o Todo por módulo. Hoy 10 de los 21 módulos se pueden marcar pero no dan acceso. Antes de poner `runtime_ready=true`, cumplir las pruebas de `docs/OPERADORES_DELEGACION_ZONAL.md`.

## Parte 5: APK

Con las partes 3 y 4 publicadas: subir versión y build a la vez en `pubspec.yaml`, `lib/main.dart` y `.github/release-request.json`, con `accion: "apk"` y las `novedades` (menú nuevo, Conductores, Solicitudes, Clientes… y que «hoy» ya sigue la hora de cada ciudad; el APK 1.1.4 todavía tiene ese error). Al unir, `android-release.yml` lo compila y lo ofrece dentro de la app. Después, poner al día `docs/START_HERE_ADMINEXPRESS.md` y `Expressdelivery/docs/ESTADO_ACTUAL.md`.

Este permiso es solo para Express Admin. El APK de Express (pasajeros y conductores) necesita que el propietario escriba «genera APK».

## Decisiones de la parte 2 (la maqueta ya las muestra)

- **Suspender o rechazar a un conductor** pide confirmar, pero no un motivo: `admin_set_driver_approval_v2` no lo recibe.
- **«Local nuevo»** no está en Solicitudes: se quitó el registro de comercios; se crean en el panel.
- **Documentos con dudas** solo aparecen al mirar el entorno de la propia cuenta; el servidor no deja ver los del otro.
- **Respondidas** no incluye las altas de conductores: están en Conductores, en Activos o Rechazados.
- **Dinero** solo lo ve el super administrador; lo decide el servidor.
- **Documentos de la ficha** conserva el visor de siempre (cada foto, vista previa y datos leídos); la maqueta lo dibuja simplificado.

## Maqueta

Al cerrar cada parte: editar `docs/maquetas/flujo-panel/generador/`, correr `python3 -I armar.py`, rehacer las `capturas/` que cambien, pasar lo hecho a «Ya está en el panel» en R34 y actualizar el mismo artefacto (enlace en `Expressdelivery/docs/maquetas/LEEME.md`; no crear otro). Si la sesión no puede escribir en ese artefacto, avisar al propietario: el archivo del repositorio es el que manda.

## Cómo comprobar

- **Pruebas:** `TZ=America/Santiago flutter test`. Fallan dos desde antes del rediseño: `admin_document_read_info_test` («sin lo leído usa lo tecleado…») y `admin_auto_approval_section_test` («la insignia de la ficha…»). Cualquier otra falla es nueva.
- **Mirar el panel con datos inventados**, sin tocar el servidor (necesita Node con Playwright):

```bash
tool/comprobar/build.sh          # una vez por cada cambio de código
mkdir -p tool/comprobar/v
node tool/comprobar/run.js tool/comprobar/v/conductores 1360 1100 super 'Elegir ciudad' Iquique Listo Conductores '#'
```

Los toques van por el texto del botón. `'#'` guarda una captura intermedia, `@x,y` toca un punto y `~400` baja la pantalla. `super` u `oper` elige la cuenta. Mirar siempre 1360 y 390 de ancho. Las respuestas inventadas están en `run.js` y `datos.js`; si una pantalla pide algo sin respuesta, al final sale «sin datos: …».

- **Publicar:** el título del commit unido lleva `[deploy-admin-central]`; luego comprobar `https://admin.expressviajes.online/version.json`.

## Pendiente de probar con sesiones reales

- Conductores y Solicitudes con la cuenta del super administrador y con la de un operador de ciudad. Solo se comprobaron con datos inventados y, en el servidor, con consultas de lectura como cada tipo de cuenta.
