## Regla permanente del propietario (2026-12-04, reemplaza la del 2026-12-02): interruptor solo en funciones grandes

- **Función grande = interruptor en el panel.** Es grande un servicio o modo nuevo, algo que mueva dinero (pagos, billetera, cupones como programa), que cambie cómo se asignan o se pagan los viajes, o una prueba para el equipo (ejemplos: «Probar mi teléfono», «Varios mototaxis a la vez»). Se puede activar y desactivar desde el panel sin pedirle a una IA, y deja en su historial cómo se originó cada caso.
- **Cambio pequeño = sin interruptor.** Una tarjeta, un botón, un texto, un banner, un marcador, un ajuste de diseño o de comportamiento menor se publica directo. Si no le gusta al propietario, pide el cambio y la IA lo revierte o lo corrige.
- **Nunca crear un interruptor por iniciativa propia.** Solo cuando el propietario lo pide. Si la IA duda de si una función es grande, lo dice y pregunta antes de publicar.
- Los interruptores pequeños que ya existen en el panel no se borran sin orden del propietario.

## Flujo permanente exigido por el propietario (2026-10-12)

1. Para Adminexpress, «despliega» significa solo `https://admin.expressviajes.online/`: misma web y mismo código para cuenta Preview o Producción, con datos/zonas/roles filtrados por identidad desde backend.
2. Para pasajero/conductor, «despliega» significa solo `https://expressviajes.online/` (Expressdelivery), QA Web primero. No crear otra web de pruebas.
3. No generar APK con cambios de web, ni versiones «APK Preview» o «QA» alternativas. Solo cuando el propietario diga **«genera APK»**, y tras verificar web o necesidad nativa, generar el único paquete oficial `com.express.usuario1` para prueba Android; Play Store/AAB requieren autorización por separado.
4. Secuencia: código único -> CI y seguridad -> despliegue canónico -> comprobar SHA/version.json -> probar con cuenta Preview -> arreglar -> Android solo a petición. Nunca afectar datos o configuraciones de taxi Producción para facilitar QA.
5. Esta regla prevalece sobre referencias antiguas de Preview web/Android o Shorebird. Ver `AGENTS.md`.

# Claude / Cloud — reglas de trabajo en Adminexpress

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


Claude, Cloud, ChatGPT, Codex y cualquier otra IA **autorizada por el propietario** pueden programar en este repositorio. No existe una regla vigente que limite a Claude/Cloud a arquitectura, lectura o revisión.

## Alcance autorizado del repositorio

Un agente de IA con credenciales/conector válidos puede, cuando la tarea del propietario lo requiera:

- leer todo el repositorio;
- crear, editar, mover o borrar código y documentación;
- modificar Flutter/Dart, SQL, migraciones, tests y GitHub Actions;
- crear ramas, commits y pull requests;
- actualizar esquemas o RPC de Supabase cuando el cambio esté autorizado;
- preparar y ejecutar despliegues cuando el propietario haya autorizado ese alcance;
- corregir documentación obsoleta.

La autorización documental **no sustituye** los permisos técnicos del proveedor: el agente solo puede usar las credenciales, conectores y permisos que realmente tenga disponibles. Nunca debe inventar acceso ni exponer secretos.

## Fuente de verdad

Leer en este orden antes de cambiar arquitectura:

1. `AGENTS.md`
2. `docs/START_HERE_ADMINEXPRESS.md` (punto de partida, mapa del código, cómo publicar y estado)
3. `docs/admin-central-access.md`
4. `docs/CHANGELOG_ACTIVE.md`
5. Estado y pendientes del proyecto entero: `Expressdelivery/docs/ESTADO_ACTUAL.md`

`docs/historico/` es solo historia.

Los documentos marcados **HISTÓRICO / SUPERADO** no son instrucciones vigentes.

## Arquitectura vigente

- Una sola web: `https://admin.expressviajes.online/`.
- `/preview/` es solo una ruta heredada que redirige al panel central.
- Un solo Supabase principal: `zgpijrznvaskgcmauwxx`.
- Preview/Producción se determina por la cuenta autenticada, no por build, URL ni selector.
- Rol, zona y módulos se resuelven con `admin_access_context()`.
- `account_runtime_bindings.environment` fija `preview` o `production`.
- La verificación de identidad está integrada en la ficha del conductor; no debe recrearse un menú duplicado.

## Paridad obligatoria Preview / Producción

Para cualquier cambio no visual, Claude/Cloud y cualquier otro agente deben aplicar `docs/PREVIEW_PRODUCTION_PARITY_RULE.md`.

En resumen: una sola implementación compartida, más una rama temporal `preview/<slug>` para validar el mismo cambio con datos Preview antes del merge. No crear una segunda versión permanente del código.

## Reglas de seguridad

- No guardar service-role keys, passwords, tokens, keystores ni secretos en Git.
- No reintroducir `ADMIN_ENV`, un segundo bundle web ni `_previewScopedModules`.
- No crear una segunda página administrativa por entorno.
- No publicar Producción o Google Play sin autorización explícita del propietario y validaciones verdes.
- Mantener trazabilidad con ramas/commits/migraciones y actualizar documentación cuando cambie una regla operativa.

## Maquetas: la guía del panel (propietario, 2026-12-24)

Todo cambio de pantalla o de flujo del panel se hace a la vez en la maqueta (`docs/maquetas/flujo-panel/` y su artefacto https://claude.ai/artifact/XrTeaaN21vdmWVZLYQYVcg) y en el código. Las otras tres maquetas y el orden de trabajo están en `Expressdelivery/docs/maquetas/LEEME.md`.

## Mapa del código y skills (propietario, 2026-12-27)

- **Consultar el mapa del código antes de cambiar algo.** Toda sesión usa la skill `mapa-codigo` (`python3 scripts/mapa_codigo/mapa.py buscar|ver|impacto …`) para ir al archivo concreto y ver qué puede dañarse, sin leer archivos enteros. Con `--todos` une Expressdelivery, Adminexpress y Express_Restaurante: usarlo al tocar la base de datos o una Edge Function. Es una guía: se confirma en el código. Graphify se instala solo al abrir una sesión en la nube (`.claude/hooks/session-start.sh`).
- **Mantener el mapa al día en cada cambio (propietario, 2026-12-27).** Todo lo que se agregue, mejore o quite, sea de pasajero, conductor, restaurante o admin, queda reflejado en el mapa en el mismo PR. Las pantallas y servicios se leen solos: al terminar, comprobar con `mapa.py buscar` que lo nuevo sale y lo quitado no. Con una migración nueva: `mapa.py actualizar`, incluir `base_datos.json` y comprobar con `mapa.py revisar`; si es de Expressdelivery, repetirlo en los otros dos repositorios. Antes de consultar, traer lo último de `main`. Pasos en la skill `mapa-codigo`.
- **Las skills del proyecto van en el repositorio**, en `.claude/skills/<nombre>/SKILL.md`: así las tienen todas las sesiones. Las de la cuenta del propietario ya llegan solas y no se copian aquí.

## Flujo de agentes: modelos fijos (propietario, 2026-12-24)

- **Opus 5.6** piensa, coordina y revisa. **`programador` = Sonnet 5.6** escribe el código. **`explorador` = Haiku** lee, busca y revisa el diff.
- Todo agente se lanza con uno de esos dos tipos, que ya tienen el modelo fijado en `.claude/agents/`. Prohibido usar Opus en un agente o lanzar los tipos incluidos (`Explore`, `general-purpose`, `Plan`, copias de la sesión) para leer o revisar: heredan Opus y gastan muchos más tokens. Si alguna vez no hay otra opción, se indica `model: haiku` (leer) o `model: sonnet` (programar).
- No se lanzan varios exploradores para lo que puede hacer uno o una búsqueda directa.
- El coordinador abre el PR, espera CI y publica según las reglas de arriba.
