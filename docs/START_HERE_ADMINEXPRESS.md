# Adminexpress: empieza aquí

Punto de partida para cualquier persona o IA que trabaje en el panel. Actualizado el 2026-12-24. Las reglas del propietario están en `CLAUDE.md` y mandan sobre este archivo. Todo se escribe en español.

> El panel sigue su maqueta. Qué quedó distinto y cómo comparar: [`CONTINUAR_MAQUETA_PANEL.md`](CONTINUAR_MAQUETA_PANEL.md).

## 1. Qué es

Panel de administración de Express. Hay **una sola web**: `https://admin.expressviajes.online/` (`lib/main.dart`). La versión publicada se ve en `/version.json`.

**App Android «Express Admin»** (`com.expressdelivery.admin`): el mismo código de la web, con avisos en el teléfono. No está en Google Play: cada APK se ofrece como actualización dentro de la propia app.

- **Backend compartido con la app:** Supabase `zgpijrznvaskgcmauwxx`.
- **App y web de pasajeros y conductores:** repositorio `jorge2610g/Expressdelivery`, que tiene la guía general del proyecto en `docs/START_HERE.md` y el estado en `docs/ESTADO_ACTUAL.md`.
- `/preview/` es solo una redirección heredada. No existe un panel de Preview aparte.

## 2. Acceso y entornos

- **Prueba y Producción las decide la cuenta** (`account_runtime_bindings.environment`), no la URL ni el build.
- El rol, la zona y los módulos salen de `admin_access_context()`.
- Las secciones de operaciones pueden **filtrar** por Prueba o Producción («Mostrar datos», arriba en Zonas). Servicios de zona, Restaurante, Supermercado y todo Market (locales, categorías, banners, secciones de inicio, disponibilidad) son independientes por entorno: lo que se ve y se edita es el entorno elegido, y al guardar el otro entorno conserva su valor. El filtro no concede permisos.
- Los operadores delegados trabajan solo en su zona (`docs/OPERADORES_DELEGACION_ZONAL.md`).
- **Interruptores por alcance** (entorno + país + zona) con `feature_switch_enabled_v1`, en las pestañas de reglas de cada módulo (`lib/admin_rules.dart`). Solo se crean en funciones grandes y por orden del propietario. No se borran sin orden.

## 3. Mapa del código

Para ir directo a algo concreto, usar el mapa (skill `mapa-codigo`): `python3 scripts/mapa_codigo/mapa.py buscar tarifa`, `ver <archivo>` o `impacto <archivo o tabla>`. Con `--todos` incluye Expressdelivery y Express_Restaurante.

| Archivo | Contenido |
|---|---|
| `lib/admin_panel.dart` | Estructura del panel, menú y secciones |
| `lib/admin_control_sections.dart` (~10 000 líneas) | Zonas, tarifas, servicios, portada y ajustes por zona |
| `lib/admin_config_pages.dart`, `lib/admin_rules.dart` | «Reglas de viajes», «Enlaces y redes» y las pestañas de reglas de cada módulo |
| `lib/admin_restaurant_panel_access.dart`, `lib/restaurant_panel_*.dart` | «Ir al panel del restaurante»: acceso temporal de 30 minutos, en el entorno elegido arriba |
| `lib/admin_marketplace*.dart`, `lib/admin_delivery_*.dart` | Market: locales, pedidos, liquidaciones y comisiones |
| `lib/admin_driver_*.dart` | Conductores: documentos, solicitudes, tutoriales, prioridad, niveles y suscripciones |
| `lib/admin_shell.dart`, `lib/admin_home.dart` | Menú de 18 módulos e Inicio |
| `lib/admin_people_board.dart`, `lib/admin_drivers_board.dart`, `lib/admin_person_money.dart` | Lista de personas (Conductores, Clientes, Saldos), y saldo y planes de una persona |
| `lib/admin_module_ui.dart`, `lib/admin_rules.dart` | Piezas comunes: página de módulo, tarjetas, pestañas con cantidad y reglas |
| `lib/admin_customers_board.dart`, `lib/admin_support_board.dart`, `lib/admin_alerts_*.dart` | Clientes, Soporte y Alertas |
| `lib/admin_stores_*.dart` | Restaurantes y Súper: lista y ficha del local |
| `lib/admin_pricing_*.dart`, `lib/admin_cities_*.dart` | Servicios y precios, y Ciudades |
| `lib/admin_money_*.dart`, `lib/admin_promos_*.dart`, `lib/admin_sales_advisors.dart` | Dinero, Promociones y Asesores de ventas |
| `lib/admin_notices_*.dart`, `lib/admin_reports_*.dart`, `lib/admin_operator*.dart` | Avisos, Reportes y Equipo |
| `tool/comprobar/` | Panel con datos inventados para mirarlo en el navegador sin tocar el servidor |
| `lib/admin_benefits.dart`, `lib/admin_gift_coupons.dart` | Beneficios y cupones |
| `lib/admin_single_app_release.dart` | Builds y actualizaciones de la app (`app_releases`) |
| `lib/admin_environment_*.dart` | Entorno de la cuenta y reportes por entorno |
| `lib/partner_panel.dart` | Panel de socios |
| `lib/core/` | Arranque y UI común |
| `supabase/migrations/` | Migraciones propias del panel. La mayoría de las migraciones están en Expressdelivery |

## 4. Cómo se trabaja

1. Trabajar en la rama de la sesión, hacer un cambio mínimo y correr `flutter analyze` y `flutter test`.
2. Abrir el PR en borrador, marcarlo listo, esperar el CI en verde y unir con squash.
3. **Publicar:** `deploy-web.yml` solo despliega si el mensaje del commit unido lleva `[deploy-admin-central]`, o con el workflow manual. Poner esa marca en el título del squash cuando el cambio deba publicarse.
4. Comprobar `https://admin.expressviajes.online/version.json`.
5. Anotar el cambio en `docs/CHANGELOG_ACTIVE.md`.
6. Los cambios de base de datos son migraciones nuevas, probadas antes con rollback.
7. No mover `docs/PREVIEW_AUTHORIZED.md`: lo lee el workflow `validate-deploy-guard.yml`.

## 5. App Android y maqueta

- **Generar el APK** (solo cuando el propietario lo pide): subir la versión en `pubspec.yaml` y `lib/main.dart`, y escribir `accion: "apk"` y `novedades` en `.github/release-request.json`. Al unir en `main`, `android-release.yml` compila, firma y lo anuncia dentro de la app a quien tenga una versión anterior. La firma está fuera del repositorio (`admin-build-worker`).
- **La maqueta es la guía:** `docs/maquetas/flujo-panel/`. Todo cambio de pantalla o de flujo va a la vez en la maqueta y en el código.

## 6. Estado (2026-12-24)

- **Versión 1.1.22 (70)**, web y Android: todos los módulos con datos por ciudad se pueden dar a un operador, solo de su ciudad.
- **Versión 1.1.21 (69)**, web y Android: suspendidos por cancelar en Clientes y Conductores, mensajes claros cuando el servidor está ocupado o no responde, redes sociales por país y ciudad, todo el panel sigue la ciudad y el entorno elegidos, tutoriales por ciudad y entorno, mapa del viaje en terminados y cancelados, precios separados por entorno, formas de pedir, Socure, una sola foto del conductor, horarios que pasan la medianoche, «Pedidos y viajes», liquidaciones por país, PIN del cliente, zona predeterminada, Configuración ordenada, operador de ciudad y panel del restaurante por entorno.
- **Rediseño completo (grupo R de la maqueta), en la web:** los 18 módulos del menú usan el diseño nuevo. Android lo trae desde la 1.1.5. Cómo se hizo: `docs/historico/REDISENO_PANEL_2026-12-24.md`.
- **Falta probar con sesiones reales** (solo se comprobó con datos inventados, 1360 y 390 de ancho): los módulos nuevos como super administrador y como operador de ciudad.
- **Lluvia:** la medición del clima de Trinidad está apagada en el servidor desde el 2026-12-16 y el recargo también; encender el interruptor no cobra nada hasta reactivarla.
- **Esperando al propietario:** las reglas de Demanda, y si el cobro al pasajero por cancelar vale durante los primeros 5 minutos (hoy) o después.
- **Operadores:** 10 de los 21 módulos se pueden marcar pero todavía no dan acceso; el panel lo dice en cada uno.
- **Cortes configurables y manuales (2026-12-27):** en la web; migración `20270101010000_cortes_configurables_y_manuales` de Expressdelivery aplicada. Falta probarlos con una sesión real. Android los trae con la próxima APK.
- Los pendientes del proyecto entero están en `Expressdelivery/docs/ESTADO_ACTUAL.md`.

## 7. Documentos

| Archivo | Tema |
|---|---|
| `docs/CHANGELOG_ACTIVE.md` | Registro de cambios del panel (lo más nuevo arriba) |
| `docs/maquetas/flujo-panel/LEEME.md` | Maqueta completa del panel |
| `docs/admin-central-access.md` | Acceso por usuario |
| `docs/PREVIEW_PRODUCTION_PARITY_RULE.md` | Paridad entre Prueba y Producción |
| `docs/AI_AGENT_POLICY.md` | Política de agentes de IA |
| `docs/OPERADORES_DELEGACION_ZONAL.md` | Operadores por zona |
| `docs/DEUDAS_ADMIN_ZONAL_2026-10-23.md` | Deudas y ajustes por zona |
| `docs/ZONE_CANCELLATION_FEES.md` | Cobros por cancelación |
| `docs/CURRENCY_FARE_ROUNDING_2026-10-12.md` | Redondeo de tarifas |
| `docs/GOOGLE_PLAY_PRODUCTION_AUTO_SYNC.md` | Sincronización con Play Producción |
| `docs/ADMOB_ADMIN_CONTROLS.md` | AdMob retirado |
| `docs/historico/` | **Solo historia.** No da instrucciones |
