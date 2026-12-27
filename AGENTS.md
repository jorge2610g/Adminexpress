# AGENTS.md — Adminexpress

## ACTUALIZACIÓN PRIORITARIA DEL PROPIETARIO (2026-10-26): UN SOLO ADMIN CON CONFIGURACIÓN COMPARTIDA
- Un solo Admin Express y una sola configuración canónica para ciudades, zonas, cobertura, tarifas y servicios. Prueba y Producción reutilizan esa misma configuración.
- El backend asigna el contexto por cuenta. Las secciones operativas pueden filtrar Prueba/Producción para administradores autorizados, manteniendo cada viaje, pedido, pago y cuenta dentro de su contexto. El filtro de interfaz no sustituye RLS/RPC ni altera la configuración compartida.
- No volver a separar el panel, crear Admin Preview, duplicar ciudades/servicios ni hacer un cambio global de sesión para ver operaciones de otro contexto.
- Esta directiva reemplaza la afirmación anterior “No existe selector manual Preview/Producción dentro de la misma cuenta” únicamente respecto del filtro interno por sección. La sesión y sus autorizaciones siguen siendo obligatorias; no se amplían permisos por mostrar el filtro.
- Antecedentes de la unificación por cuenta: `docs/historico/UNIFIED_ACCOUNT_ENVIRONMENT_HANDOFF_20261026.md`.

## ACLARACIÓN PRIORITARIA DEL PROPIETARIO (2026-10-13): MISMO CÓDIGO EN PRUEBA Y PRODUCCIÓN

- Cada implementación de Express Web o Adminexpress se integra **una sola vez**, en el mismo código y la misma web canónica. Al desplegarla, su código y pantallas deben estar presentes tanto para cuentas Preview como para cuentas Producción: **no existe un despliegue exclusivamente Preview**, otro bundle ni retraso de implementación de Producción.
- El propietario prueba con su **cuenta Preview**; el uso de esa cuenta **no autoriza a bloquear el inicio de sesión, la navegación ni los servicios existentes de las cuentas de Producción**, ni a aplicar un veto general a las funciones nuevas por el mero hecho de estar pendientes de QA.
- **Disponibilidad de código no equivale a activación de un servicio de negocio.** Mantener los controles existentes por zona, rol, permisos y canal; una función nueva puede estar implementada y desplegada para ambos contextos y tener su módulo comercial (p. ej., Market) deshabilitado para usuarios reales por configuración hasta que se active expresamente. No encender ni apagar flags de Producción en respuesta a un despliegue sin instrucción concreta del propietario.
- Si se cambia un parámetro en Preview, modificar únicamente los datos Preview; si se activa un servicio en Producción, hacerlo por su ajuste específico, sin modificar el código ni crear nueva aplicación. No mezclar datos de viajes, pedidos, dinero o cuentas entre contextos.
- **Interpretación de «despliega para que pruebe»:** publicar la implementación común en la URL oficial y verificar que el usuario Preview puede probarla; los usuarios de Producción deben conservar acceso y comportamiento normal. No bloquear toda Producción ni esperar una segunda publicación para que el código exista allí. **Solo generar APK cuando se solicite expresamente.**
- Si una regla antigua parece exigir bloqueo general de funciones o implementación diferida para Producción, prevalece esta aclaración. Conservar, en cambio, autorizaciones explícitas y switches de seguridad por servicio.

## FLUJO OBLIGATORIO DE PUBLICACIÓN DEL PROPIETARIO (2026-10-12)

- **«Despliega en Adminexpress», «despliega para probar», «sube a prueba»** significa compilar, validar y publicar **la única web administrativa canónica https://admin.expressviajes.online/**. No publicar páginas adicionales, Admin Preview, subdominios ni APK.
- **«Despliega pasajero/conductor»** se dirige a la única Express Web **https://expressviajes.online/** (repositorio `Expressdelivery`), no a Adminexpress ni a otro sitio.
- **«Genera APK»** es una solicitud distinta y explícita: solo entonces crear **un único APK oficial `com.express.usuario1`**, para QA físico Android después de aprobar Web; permitir excepción anterior solo cuando una capacidad nativa no pueda probarse en Web. Nunca APK Preview/QA paralelo, AAB o Google Play implícitos.
- **Prueba/Preview y Producción están dentro del mismo frontend/binario y proyecto Supabase**, asignadas por la **cuenta autenticada**. Al entrar con cuenta de Prueba deben filtrarse todas las zonas, tarifas, viajes, pedidos, comercios, conductores, premios, documentos, liquidaciones, permisos y operaciones, sin mezclar registros ni acciones con usuarios reales. Aplicar control de backend/RLS/RPC además de UI.
- **Orden:** desarrollar una sola implementación -> CI/build + revisión de permisos y aislamiento -> publicar en dominio canónico solicitado -> verificar versión exacta `version.json` y página accesible -> propietario revisa con cuenta de Prueba -> corregir -> solo cuando solicite APK, generar el único paquete Android.
- **Alcance:** el mismo código se publica simultáneamente para cuentas Preview y Producción; la cuenta Preview sirve para validarlo, **no para bloquear Producción**. Mantener sin cambios los flags específicos de activación comercial (por zona/canal) y la operación real de taxi hasta solicitud explícita. No publicar Play Store ni crear entornos adicionales. Las ramas PR/QA solo revisan código.
- Si textos antiguos de este repositorio contradicen estas reglas, son **HISTÓRICOS / SUPERADOS**. No volver a interpretarlos como instrucciones para duplicar servicios o APK.

## REGLA ABSOLUTA DEL PROPIETARIO (2026-10-12): UNA WEB + UNA APP

> **App del panel (2026-12-23, pedida por el propietario):** `com.expressdelivery.admin` («Express Admin») es la app Android de este mismo panel, con el mismo código que la web, para recibir avisos en el teléfono. No es una segunda app de usuarios ni un entorno aparte. Igual que las demás, solo se genera cuando el propietario escribe «genera APK», y nunca se publica en Google Play sin su orden. Cada APK compilado con `accion: "apk"` se ofrece como actualización dentro de la propia app a todos los que entran al panel: subir siempre la versión y escribir `novedades`.

> **«Genera APK» es un solo paso (propietario, 2026-12-27).** Se genera el APK de cada app que toca el cambio, sin que tenga que nombrarlas, y cada una llega sola a su destino:
> - **Express Admin** (este repositorio): subir la versión en `pubspec.yaml` y `lib/main.dart`, y escribir `accion: "apk"` y `novedades` en `.github/release-request.json`. Al unir en `main`, se compila, se firma y se ofrece como actualización dentro de la propia app. No va a Google Play.
> - **Express** (pasajeros y conductores) y **Express Aliados** (restaurantes): suben a la Prueba interna de Google Play. Los pasos están en sus repositorios.
> - Producción, actualización crítica y avisos a usuarios siguen exigiendo una orden aparte.

- **Una sola web administrativa:** https://admin.expressviajes.online/ (repositorio Adminexpress). No crear Admin Preview, sitio espejo, Vercel Preview, GitHub Pages externo ni una segunda URL para pruebas.
- **Una sola aplicación Android oficial:** Expressdelivery, package `com.express.usuario1`. No crear, compilar, desplegar ni actualizar un APK con package `com.express.usuario.preview` o `com.express.usuario.qa`.
- **Prueba y Producción son contextos internos de datos, NO aplicaciones ni despliegues independientes.** La cuenta autenticada determina el contexto en Supabase; nunca por URL, selector manual ni una APK diferente.
- Cuando se pida «probar en Preview», «subir a prueba», «ver en prueba» o similar, usar el **mismo panel/la misma app** con una cuenta de prueba y datos de prueba aislados. No interpretar esas palabras como autorización para crear otra web/aplicación.
- Cualquier cambio de esta arquitectura exige una revocación expresa de esta regla por parte del propietario, no una inferencia a partir de la palabra «Preview».
- El código publicado es compartido: proteger funciones todavía no aprobadas con controles de acceso/feature flags y reglas backend; no exponerlas a producción solo porque se despliegue el mismo bundle.
- Las ramas temporales y los PR de revisión son permitidos; no representan otra web ni otra app. Mantener CI y QA en el mismo código y probar el APK oficial firmado antes de publicarlo.
- No borrar ni relajar el aislamiento por cuenta, zona, permisos, RLS, RPC, tarifas, viajes, pedidos o liquidaciones. Mantener en servicio taxi y producción.


> **Arquitectura vigente desde 2026-10-11.**
> Este archivo es la regla principal para IAs/agentes de código y desarrolladores.
> Cualquier documento anterior que contradiga este archivo queda superado.

## Leer antes de editar

1. `docs/START_HERE_ADMINEXPRESS.md` (punto de partida, mapa del código, cómo publicar y estado)
2. `docs/AI_AGENT_POLICY.md`
3. `docs/admin-central-access.md`
4. `docs/CHANGELOG_ACTIVE.md`

La idea de una app «Express Repartidor» separada quedó revocada: los repartidores usan la app Express. `docs/historico/` es solo historia.

Los archivos marcados **HISTÓRICO / SUPERADO** sirven solo para trazabilidad.

## Política de IA

Claude/Cloud, ChatGPT, Codex y cualquier otra IA autorizada por el propietario **pueden programar y editar todo el repositorio** dentro de sus permisos técnicos reales.

No existe una regla vigente que limite a Claude/Cloud a arquitectura o revisión.

Pueden trabajar sobre:

- `lib/`, `test/`, `web/`;
- `supabase/` y migraciones;
- `.github/` y workflows;
- `docs/`;
- ramas, commits, PR y merges;
- despliegues cuando el propietario haya autorizado ese alcance.

La documentación no crea credenciales ni permisos externos. Si un agente no tiene acceso técnico, debe decirlo y no simular cambios.

## Arquitectura obligatoria

Adminexpress tiene **una sola web administrativa**:

`https://admin.expressviajes.online/`

Reglas:

- `/preview/` ya no es otro panel; solo redirige a la raíz.
- Un solo proyecto Supabase: `zgpijrznvaskgcmauwxx`.
- Preview/Producción se determina por la **cuenta autenticada**.
- No existe selector manual Preview/Producción dentro de la misma cuenta.
- No existe un build distinto con `ADMIN_ENV`.
- No volver a crear dos árboles de navegación ni dos bundles web.
- No reintroducir `_previewScopedModules`.
- No reintroducir `PREVIEW_AUTHORIZED` como mecanismo de publicación de otro bundle.

## Regla obligatoria de paridad Preview / Producción

Todo cambio **no visual** de flujo, backend, permisos, RPC, SQL, configuración o comportamiento debe quedar funcionando también en Preview antes de considerarse terminado.

- el código es único y compartido;
- para cada cambio funcional/backend se crea una rama temporal `preview/<slug>` para validar el mismo commit con datos Preview;
- esa rama NO puede convertirse en otra implementación permanente;
- si QA exige correcciones, se corrige la rama principal del cambio y Preview se vuelve a sincronizar al mismo código;
- no se acepta “Producción ahora y Preview después” salvo excepción explícita del propietario;
- cambios visuales puros quedan fuera si no alteran flujo, consultas, permisos ni acciones.

Contrato completo: `docs/PREVIEW_PRODUCTION_PARITY_RULE.md`.

## Acceso por usuario

La sesión administrativa se resuelve con:

- `admin_current_runtime_environment()`
- `admin_environment_allowed(p_channel)`
- `admin_access_context()`
- `admin_set_panel_access_v2(...)`

Tablas/campos relevantes:

- `admin_users.access_role`
- `admin_users.zone_id`
- `admin_users.allowed_modules`
- `admin_users.allow_preview`
- `admin_users.allow_production`
- `account_runtime_bindings.environment`

El usuario puede quedar ligado a:

- entorno `preview` o `production`;
- rol;
- zona/ciudad;
- módulos concretos.

No crear otra web para operadores de ciudad. Todos usan el mismo panel.

## Roles actuales

- `super_admin`: administración general.
- `zone_monitor`: acceso de zona, solo lectura y módulos operativos definidos.
- `operator`: operador de una zona asignada, solo Producción y solo módulos que el servidor marque como preparados y le asigne. Los RPC de operador deben validar rol, zona, entorno y módulo en cada llamada.

Se pueden añadir nuevos roles en el mismo modelo de permisos.

## Identidad de conductor

La validación de identidad/documentos está integrada en la **ficha del conductor**.

No volver a mostrar entradas laterales separadas:

- Verificación de identidad;
- Verificación manual.

El código de componentes antiguos puede permanecer temporalmente para compatibilidad/rollback, pero no debe crear navegación duplicada.

## Backend

Supabase principal:

`zgpijrznvaskgcmauwxx`

Adminexpress comparte backend con `jorge2610g/Expressdelivery`.

La seguridad debe existir en backend/RPC; ocultar un botón no sustituye autorización.

## Módulos globales

Builds, Reportes y Auditoría siguen siendo módulos globales de Express.

Los módulos operativos pueden requerir zona/ciudad según el rol.

## App Builder

Adminexpress no compila Android dentro del navegador.

Flujo:

`Adminexpress -> build_jobs -> GitHub Actions Expressdelivery -> APK/AAB -> release`

No regenerar firma Android ni publicar Google Play sin autorización explícita.

## Secretos

Nunca guardar en Git:

- Supabase service role;
- Twilio secrets;
- Mercado Pago secrets;
- GitHub tokens;
- keystore;
- passwords de firma.

## Antes de merge

Para cambios sustanciales:

- ejecutar las validaciones disponibles;
- mantener compilación web en verde;
- validar permisos backend;
- actualizar migraciones si cambia Supabase;
- actualizar documentación vigente en la misma entrega.

## No hacer

- no volver a dos paneles;
- no decidir entorno por URL/build;
- no mezclar datos Preview/Producción fuera de las reglas del usuario;
- no dar más módulos a un operador que los autorizados;
- no activar SMS/AdMob/funciones sensibles por defecto;
- no publicar Producción o Google Play sin autorización explícita;
- no usar documentos históricos como instrucciones vigentes.
