# Adminexpress: empieza aquí

Punto de partida para cualquier persona o IA que trabaje en el panel. Actualizado el 2026-12-19. Las reglas del propietario están en `CLAUDE.md` y mandan sobre este archivo. Todo se escribe en español.

## 1. Qué es

Panel web de administración de Express. Hay **una sola web**: `https://admin.expressviajes.online/` (`lib/main.dart`). La versión publicada se ve en `/version.json`.

- **Backend compartido con la app:** Supabase `zgpijrznvaskgcmauwxx`.
- **App y web de pasajeros y conductores:** repositorio `jorge2610g/Expressdelivery`, que tiene la guía general del proyecto en `docs/START_HERE.md` y el estado en `docs/ESTADO_ACTUAL.md`.
- `/preview/` es solo una redirección heredada. No existe un panel de Preview aparte.

## 2. Acceso y entornos

- **Prueba y Producción las decide la cuenta** (`account_runtime_bindings.environment`), no la URL ni el build.
- El rol, la zona y los módulos salen de `admin_access_context()`.
- Las secciones de operaciones pueden **filtrar** por Prueba o Producción («Mostrar datos», arriba en Zonas). Servicios de zona, Restaurante, Supermercado y todo Market (locales, categorías, banners, secciones de inicio, disponibilidad) son independientes por entorno: lo que se ve y se edita es el entorno elegido, y al guardar el otro entorno conserva su valor. El filtro no concede permisos.
- Los operadores delegados trabajan solo en su zona (`docs/OPERADORES_DELEGACION_ZONAL.md`).
- **Interruptores por alcance** (entorno + país + zona) con `feature_switch_enabled_v1`, en la tarjeta «Funciones de la app» (`lib/admin_feature_switches_card.dart`). Solo se crean en funciones grandes y por orden del propietario. No se borran sin orden.

## 3. Mapa del código

| Archivo | Contenido |
|---|---|
| `lib/admin_panel.dart` | Estructura del panel, menú y secciones |
| `lib/admin_control_sections.dart` (~10 000 líneas) | Zonas, tarifas, servicios, portada y ajustes por zona |
| `lib/admin_marketplace*.dart`, `lib/admin_delivery_*.dart` | Market: locales, pedidos, liquidaciones y comisiones |
| `lib/admin_driver_*.dart` | Conductores: documentos, solicitudes, tutoriales, prioridad, niveles y suscripciones |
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

## 5. Estado (2026-12-19)

- **Publicado:** 1.0.2+47, commit `ca34981` (#345, «Mostrar datos» Prueba/Producción arriba y portada por entorno), el 2026-12-19 04:24 UTC.
- **Últimas uniones:** #340 (mapa en vivo del repartidor), #342 (servicios de zona por entorno) y #345.
- Los pendientes del proyecto entero están en `Expressdelivery/docs/ESTADO_ACTUAL.md`.

## 6. Documentos

| Archivo | Tema |
|---|---|
| `docs/CHANGELOG_ACTIVE.md` | Registro de cambios del panel (lo más nuevo arriba) |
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
