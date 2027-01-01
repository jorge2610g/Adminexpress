import 'dart:async';

import 'package:flutter/material.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_dropdown_field.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/supabase_client.dart';
import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'admin_module_ui.dart';
import 'core/admin_ui.dart';
import 'admin_services_model.dart' show svGreen, svRed;
import 'core/admin_controls.dart';

/// One Express Android package. The signed Production candidate itself is
/// tested/certified; no permanent Preview APK is involved.
class AdminSingleAppReleasePage extends StatefulWidget {
  const AdminSingleAppReleasePage({
    super.key,
    required this.productionAccess,
    this.zoneId,
    this.canEdit = true,
    this.canNotify = false,
    this.rpc,
  });
  // Capability from server-side admin_access_context; never a Preview/Production UI mode.
  final bool productionAccess;
  // Optional scoped zone from the canonical admin selector.
  // The release itself is always global, while notices may target one zone.
  final String? zoneId;
  final bool canEdit;
  final bool canNotify;
  final AdminSettingsRpc? rpc;

  @override
  State<AdminSingleAppReleasePage> createState() =>
      _AdminSingleAppReleasePageState();
}

class _AdminSingleAppReleasePageState extends State<AdminSingleAppReleasePage> {
  bool _howOpen = false;
  Map<String, dynamic> status = const {};
  List<Map<String, dynamic>> releases = const [];
  Map<String, dynamic>? noticeBuild;
  // Última compilación firmada y lista (la que se subió a Prueba interna).
  Map<String, dynamic>? internalBuild;
  List<Map<String, dynamic>> distributions = const [];
  int request = 0;
  Map<String, dynamic> publishedRelease = const {};
  String? error;
  bool loading = true;
  bool busy = false;
  Timer? _playSyncRefresh;

  bool get canManage => widget.productionAccess && widget.canEdit;

  Future<dynamic> _rpc(String name, {Map<String, dynamic>? params}) async => widget.rpc != null
      ? await widget.rpc!(name, params)
      : await supabase.rpc(name, params: params);
  Map<String, dynamic> get candidate {
    final raw = status['candidate'];
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }

  Map<String, dynamic> get verification {
    final raw = status['verification'];
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }

  @override
  void initState() {
    super.initState();
    _refresh();
    _playSyncRefresh = Timer.periodic(const Duration(minutes: 3), (_) {
      if (mounted && !busy) _refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _playSyncRefresh?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminSingleAppReleasePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productionAccess != widget.productionAccess) _refresh();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!mounted) return;
    final ticket = ++request;
    if (!silent) setState(() => loading = true);
    try {
      final results = await Future.wait([
        _rpc('admin_single_app_release_status'),
        _rpc('admin_build_list'),
        _rpc('latest_app_release',
          params: {'p_platform': 'android'}),
        _rpc('admin_android_update_distributions'),
      ]);
      if (!mounted || ticket != request) return;
      final rawStatus = results[0];
      final rawRows = results[1];
      final rawPublished = results[2];
      final rawDistributions = results[3];
      final androidRows = (rawRows is List ? rawRows : const [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .where((row) => row['platform'] == 'android')
          .toList();
      setState(() {
        publishedRelease = rawPublished is Map
            ? Map<String, dynamic>.from(rawPublished)
            : <String, dynamic>{};
        status = rawStatus is Map
            ? Map<String, dynamic>.from(rawStatus)
            : <String, dynamic>{};
        distributions = (rawDistributions is List ? rawDistributions : const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        // El aviso (normal o crítico) es el de la versión que Google Play confirmó en
        // Producción. Una build más nueva en prueba interna no ocupa su lugar.
        final verifiedId = status['production_verified_build_job_id']?.toString();
        final inPlay = androidRows
            .where((row) => verifiedId != null && row['id']?.toString() == verifiedId);
        noticeBuild = inPlay.isEmpty ? null : inPlay.first;
        final signed = androidRows
            .where((row) => row['status'] == 'ready' &&
                row['signing_mode'] == 'production' && row['aab_url'] != null)
            .toList()
          ..sort((a, b) => _buildOf(b).compareTo(_buildOf(a)));
        internalBuild = signed.isEmpty ? null : signed.first;
        releases = androidRows
            .where((row) => row['artifact_type'] == 'apk+aab')
            .take(15)
            .toList();
        error = null;
        loading = false;
      });
    } catch (e) {
      if (!mounted || ticket != request) return;
      setState(() {
        error = friendlyError(e);
        loading = false;
      });
    }
  }

  static int _buildOf(Map<String, dynamic> row) =>
      int.tryParse(row['build_number']?.toString() ?? '') ?? 0;

  /// Lanza como crítica la última versión subida a Prueba interna con la sola
  /// confirmación del administrador, sin esperar al sondeo de Google Play.
  Future<void> _confirmPlayRelease(Map<String, dynamic> build) async {
    if (!canManage || busy) return;
    final label = 'Express ${build['version_name']} (${build['build_number']})';
    final notes = TextEditingController(
        text: 'Actualiza Express para seguir usándola.');
    var confirmed = false;
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          titlePadding: adminTitlePadding(context),
          title: const AdminDialogHeader(child: Text('Lanzar actualización crítica')),
          content: SizedBox(
            width: 475,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$label. Las versiones anteriores quedan bloqueadas hasta '
                    'actualizar${widget.canNotify ? ' y se envía el aviso a pasajeros y conductores' : ''}. '
                    'Si todavía no está en Play Store, nadie con una versión '
                    'anterior podrá usar la app.'),
                const SizedBox(height: 12),
                TextField(
                  controller: notes,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 800,
                  decoration: const InputDecoration(
                      labelText: 'Texto del aviso en la app'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: confirmed,
                  onChanged: (value) => setDialog(() => confirmed = value == true),
                  title: const Text(
                      'Confirmo que esta versión ya está en producción de Play Store'),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: confirmed
                  ? () => Navigator.pop(dialogContext, notes.text.trim())
                  : null,
              child: const Text('Lanzar crítica'),
            ),
          ],
        ),
      ),
    );
    notes.dispose();
    if (text == null || busy || !mounted) return;
    setState(() => busy = true);
    try {
      await _rpc('admin_confirm_play_release_v1', params: {
        'p_build_id': build['id'],
        'p_notes': text,
        'p_confirmed': true,
      });
      var done = '$label lanzada como crítica.';
      if (widget.canNotify) {
        try {
          await _rpc('admin_send_app_update_push_v1', params: {
            'p_channel': 'production',
            'p_build_number': build['build_number'],
            'p_audience': 'all',
            'p_zone_id': null,
          });
          done = '$done Aviso enviado.';
        } catch (e) {
          done = '$done El aviso no se envió: usa «Enviar aviso». $e';
        }
      }
      await _refresh();
      _message(done);
    } catch (e) {
      _message('No se pudo realizar la operación: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _message(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message.toString())));
  }

  Future<void> _call(String rpc, Map<String, dynamic> params,
      String confirmationMessage, {bool showResult = false}) async {
    if (!canManage || busy) return;
    setState(() => busy = true);
    try {
      final result = await _rpc(rpc, params: params);
      await _refresh();
      _message(showResult && result != null
          ? '$confirmationMessage ID: $result'
          : confirmationMessage);
    } catch (e) {
      _message('No se pudo realizar la operación: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _confirm(String title, String detail, String action) async {
    if (!canManage || busy) return false;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(title)),
            content: Text(detail),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _queue() async {
    if (!canManage || busy) return;
    // Keep the semantic version aligned with the latest signed candidate; only
    // the next Play versionCode advances after Play confirms a release.
    final playSync = status['play_sync'] is Map
        ? Map<String, dynamic>.from(status['play_sync'] as Map)
        : <String, dynamic>{};
    final currentVersion = candidate['version_name']?.toString() ??
        playSync['version_name']?.toString() ?? '1.6.4';
    final nextBuild =
        int.tryParse(status['next_google_play_build']?.toString() ?? '');
    if (nextBuild == null) {
      _message('No se creó la candidata: falta el siguiente versionCode de Google Play.');
      return;
    }
    final version = TextEditingController(text: currentVersion);
    final changes = TextEditingController();
    final data = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Preparar candidata oficial APK + AAB')),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Se usará el código vigente de main, el paquete oficial '
                'com.express.usuario1 y la firma Android existente. '
                'Al confirmar, la candidata se compilará automáticamente y el '
                'AAB se subirá a Pruebas internas en unos minutos. Las pruebas '
                'manuales del dispositivo seguirán pendientes. No se publica '
                'en Producción.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: version,
                decoration: InputDecoration(
                  labelText: 'Versión (igual a pubspec.yaml)',
                  hintText: currentVersion,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: changes,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notas del candidato',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Siguiente versionCode de Google Play: $nextBuild',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              'version': version.text.trim(),
              'notes': changes.text.trim(),
            }),
            child: const Text('Iniciar compilación'),
          ),
        ],
      ),
    );
    version.dispose();
    changes.dispose();
    if (data == null || data['version']?.isEmpty != false) return;
    if (data['version'] != currentVersion) {
      _message('Versión incorrecta: para esta candidata usa $currentVersion.');
      return;
    }
    if (int.tryParse(status['next_google_play_build']?.toString() ?? '') !=
        nextBuild) {
      _message('No se creó la candidata: el contador cambió. Actualiza el estado e inténtalo de nuevo.');
      return;
    }
    await _call('admin_queue_single_app_candidate', {
      'p_version_name': data['version'],
      'p_changelog': data['notes'],
    }, 'Candidata creada. La compilación iniciará automáticamente y subirá el AAB a Pruebas internas; QA del dispositivo seguirá pendiente. No se publica en Producción.', showResult: true);
  }

  Future<void> _certify() async {
    if (!canManage || busy || candidate['id'] == null) return;
    final notes = TextEditingController();
    var notesTooShort = false;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Registrar pruebas Android del APK real')),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Instala el APK del candidato firmado y comprueba inicio, '
                  'login, GPS/permisos, mapas, llamadas, notificaciones y '
                  'funciones de conductor/pasajero necesarias. '
                  'Registra únicamente pruebas realizadas.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notes,
                  minLines: 3,
                  maxLines: 6,
                  onChanged: (_) {
                    if (notesTooShort) {
                      setDialogState(() => notesTooShort = false);
                    }
                  },
                  decoration: InputDecoration(
                    labelText:
                        'Evidencia de las pruebas (mínimo 30 caracteres)',
                    errorText: notesTooShort
                        ? 'Describe las pruebas con al menos 30 caracteres.'
                        : null,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final evidence = notes.text.trim();
                if (evidence.length < 30) {
                  setDialogState(() => notesTooShort = true);
                  return;
                }
                Navigator.pop(context, evidence);
              },
              child: const Text('Certificar pruebas'),
            ),
          ],
        ),
      ),
    );
    notes.dispose();
    if (result == null) return;
    await _call('admin_certify_single_app_candidate', {
      'p_candidate_id': candidate['id'],
      'p_qa_notes': result,
    }, 'Pruebas registradas para esta versión.');
  }

  Future<void> _approve() async {
    final ok = await _confirm(
      'Aprobar candidato Android',
      'Se fijarán la versión y los archivos exactos del APK y AAB '
      'que ya probaste. No se recompilará para Producción.',
      'Aprobar candidato',
    );
    if (!ok) return;
    await _call('admin_approve_single_app_candidate', {
      'p_candidate_id': candidate['id'],
    }, 'Candidato Android aprobado sin una segunda aplicación de Prueba.');
  }

  Future<void> _promote() async {
    final ok = await _confirm(
      'Promover APK/AAB a Producción',
      'Se usarán exactamente los mismos archivos firmados y la misma versión '
      'hashes que fueron certificados. Esto reserva el versionCode '
      'de Google Play; NO publica automáticamente la actualización.',
      'Promover sin recompilar',
    );
    if (!ok) return;
    await _call('admin_promote_single_app_candidate', {
      'p_candidate_id': candidate['id'],
    }, 'APK/AAB promovidos sin recompilar. Queda por decidir su publicación.');
  }

  bool _isCertifiedPromotion(Map<String, dynamic> row) =>
      canManage &&
      row['status'] == 'ready' &&
      row['signing_mode'] == 'production' &&
      row['artifact_type'] == 'apk+aab' &&
      verification['promoted_build_id']?.toString() == row['id']?.toString() &&
      status['qa_certified'] == true &&
      status['approved'] == true &&
      status['promoted'] == true;

  Future<void> _publish(Map<String, dynamic> row) async {
    if (!_isCertifiedPromotion(row) || busy) return;
    var playConfirmed = false;
    var mandatory = false;
    final selection = await showDialog<Map<String, bool>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(busy: !playConfirmed, child: Text('Registrar actualización en Google Play')),
          content: SizedBox(
            width: 475,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  'Versión ${row['version_name']} · build ${row['build_number']}. '
                  'Esta operación NO sube el APK/AAB a Google Play. '
                  'Primero debes publicarlo en Play Console y confirmar '
                  'que el mismo versionCode ya está disponible para los usuarios.',
                ),
                const SizedBox(height: 12),
                const SelectableText(
                  'https://play.google.com/store/apps/details?id=com.express.usuario1',
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Confirmo que esta compilación ya está disponible en Google Play'),
                  subtitle: const Text(
                    'No continuar mientras esté en revisión ni durante un '
                    'despliegue escalonado que aún excluya a usuarios.',
                  ),
                  value: playConfirmed,
                  onChanged: (value) =>
                      setDialog(() => playConfirmed = value == true),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Actualización obligatoria'),
                  subtitle: const Text(
                    'Desactivada por defecto. Solo usar si la nueva versión '
                    'ya está disponible para todos los usuarios previstos.',
                  ),
                  value: mandatory,
                  onChanged: (value) =>
                      setDialog(() => mandatory = value == true),
                ),
                const Text(
                  'Registrar la versión activa el aviso en la aplicación '
                  'cuando detecte una versión antigua. No envía avisos masivos.',
                  style: TextStyle(fontSize: 12),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: !playConfirmed ? null :
                  () => Navigator.pop(dialogContext, {'mandatory': mandatory}),
              child: const Text('Registrar versión verificada'),
            ),
          ],
        ),
      ),
    );
    if (selection == null) return;
    // Existing production-guarded release RPC. The Android client
    // always supplies the canonical Play Store link.
    await _call('admin_publish_build', {
      'p_build_id': row['id'],
      'p_mandatory': selection['mandatory'] == true,
    }, 'Versión registrada. Google Play debe estar disponible antes de este paso.');
  }


  Map<String, dynamic>? _savedDistribution(String jobId, String channel) {
    for (final item in distributions) {
      if (item['build_job_id']?.toString() == jobId &&
          item['channel']?.toString() == channel) {
        return item;
      }
    }
    return null;
  }

  /// Configuración visual semejante a Historial de Builds → Distribución.
  /// Solo el canal production confirmado alimenta latest_app_release.
  /// Configuración de avisos EXCLUSIVA de Google Play Producción.
  /// No modifica ninguna pista Play; la app consume latest_app_release.
  Future<void> _configureDistribution(Map<String, dynamic> job) async {
    if (!canManage || busy || job['status'] != 'ready') return;
    final jobId = job['id']?.toString() ?? '';
    final verifiedId = status['production_verified_build_job_id']?.toString();
    final storeBuild =
        int.tryParse(status['production_store_build']?.toString() ?? '') ?? 0;
    final build =
        int.tryParse(job['build_number']?.toString() ?? '') ?? 0;
    if (jobId.isEmpty || verifiedId == null || jobId != verifiedId ||
        build == 0 || build != storeBuild || job['signing_mode'] != 'production') {
      _message('Solo puedes configurar la versión firmada y verificada en Play Producción.');
      return;
    }

    final saved = _savedDistribution(jobId, 'production');
    bool isCurrent = saved?['is_current'] == true;
    bool isCritical = saved?['is_critical'] == true;
    bool confirmedPlay = false;
    bool confirmedCritical = false;
    final notes = TextEditingController(
      text: saved?['notes']?.toString() ?? '',
    );
    final playUrl = TextEditingController(
      text: saved?['play_store_url']?.toString() ??
        'https://play.google.com/store/apps/details?id=com.express.usuario1',
    );

    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) {
          final mustConfirm = isCurrent && !confirmedPlay;
          final mustConfirmCritical = isCritical && !confirmedCritical;
          return AlertDialog(
            titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Distribución · Google Play Producción')),
            content: SizedBox(
              width: 510,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Configura el aviso para usuarios de Producción:'),
                    const SizedBox(height: 6),
                    Text(
                      'Express ${job['version_name']} · Build $build',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Destino: Google Play · Producción',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    AdminSwitchTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Versión actual'),
                      subtitle: const Text(
                        'Mostrar a quienes tengan una versión anterior un aviso '
                        'con botón de Play Store y opción Más tarde.',
                      ),
                      value: isCurrent,
                      onChanged: (value) => setDialog(() {
                        isCurrent = value;
                        if (!value) isCritical = false;
                        confirmedPlay = false;
                        confirmedCritical = false;
                      }),
                    ),
                    AdminSwitchTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Actualización crítica'),
                      subtitle: const Text(
                        'Exigir actualizar antes de continuar usando la aplicación. '
                        'Actívala únicamente cuando sea imprescindible.',
                      ),
                      value: isCritical,
                      onChanged: (value) => setDialog(() {
                        isCritical = value;
                        if (value) isCurrent = true;
                        confirmedPlay = false;
                        confirmedCritical = false;
                      }),
                    ),
                    if (isCritical) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F0),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          '¡Importante! Una actualización crítica puede '
                          'interrumpir a pasajeros y conductores que todavía '
                          'estén trabajando. Actívala fuera de horas críticas.',
                          style: TextStyle(
                            color: Color(0xFFB42318), fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      controller: notes,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 800,
                      decoration: const InputDecoration(
                        labelText: 'Notas de la versión',
                        hintText: 'Correcciones de estabilidad y mejoras...',
                        helperText: 'Aparecerán en el aviso de actualización.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: playUrl,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Enlace oficial de Play Store',
                      ),
                    ),
                    if (isCurrent) ...[
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: confirmedPlay,
                        onChanged: (value) =>
                          setDialog(() => confirmedPlay = value == true),
                        title: const Text(
                          'Confirmo que este Build está disponible en '
                          'Google Play Producción',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      if (isCritical)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: confirmedCritical,
                          onChanged: (value) =>
                            setDialog(() => confirmedCritical = value == true),
                          title: const Text(
                            'Confirmo que deseo bloquear versiones antiguas',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: mustConfirm || mustConfirmCritical ? null : () {
                  Navigator.pop(dialogContext, {
                    'is_current': isCurrent,
                    'is_critical': isCritical,
                    'notes': notes.text.trim(),
                    'play_store_url': playUrl.text.trim(),
                    'confirmed_play': confirmedPlay,
                    'confirmed_critical': confirmedCritical,
                  });
                },
                child: const Text('Guardar distribución'),
              ),
            ],
          );
        },
      ),
    );
    notes.dispose();
    playUrl.dispose();
    if (values == null) return;
    await _call('admin_save_android_update_distribution', {
      'p_build_id': jobId,
      'p_channel': 'production',
      'p_is_current': values['is_current'],
      'p_is_critical': values['is_critical'],
      'p_notes': values['notes'],
      'p_play_store_url': values['play_store_url'],
      'p_confirmed_in_play': values['confirmed_play'],
      'p_confirmed_critical': values['confirmed_critical'],
    }, values['is_current'] == true
      ? 'Aviso de Producción actualizado para Express Build $build.'
      : 'Distribución guardada sin aviso activo.');
  }

  Future<void> _announcePublishedRelease() async {
    final version = publishedRelease['version_name']?.toString();
    if (!canManage || !widget.canNotify || busy || version == null ||
        publishedRelease['build_number'] == null) {
      return;
    }
    setState(() => busy = true);
    var audience = 'all';
    var globalScope = true;
    final estimates = <String, Future<dynamic>>{};
    Future<dynamic> estimateFor(String audience, String? zone) =>
        estimates['$audience-$zone'] ??= _rpc('admin_app_update_audience_v1', params: {
          'p_channel': 'production',
          'p_build_number': publishedRelease['build_number'],
          'p_audience': audience,
          'p_zone_id': zone,
        });
    final selected = await showDialog<Map<String, String?>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) {
          final scopedZone = globalScope ? null : widget.zoneId;
          return AlertDialog(
            titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Avisar actualización a usuarios')),
            content: SizedBox(
              width: 485,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Express $version · build '
                    '${publishedRelease['build_number']}. '
                    'Se enviará una notificación «Nueva actualización» solo a quienes necesitan actualizar. '
                    'Al tocarla, la app abre Google Play si tiene una versión anterior; si ya está al día, '
                    'solo abre la app. No actualiza los teléfonos por sí sola.'),
                  const SizedBox(height: 14),
                  AdminDropdownField<String>(
                    initialValue: audience,
                    decoration: const InputDecoration(labelText: 'Destinatarios'),
                    items: const [
                      DropdownMenuItem(value: 'all',
                        child: Text('Todos (pasajeros y conductores)')),
                      DropdownMenuItem(value: 'drivers',
                        child: Text('Solo conductores')),
                      DropdownMenuItem(value: 'passengers',
                        child: Text('Solo pasajeros')),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialog(() => audience = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: globalScope,
                    title: const Text('Todas las zonas de Producción'),
                    subtitle: Text(widget.zoneId == null
                        ? 'Selecciona una zona en la barra del administrador '
                          'si quieres limitar los destinatarios.'
                        : 'Desactivar para usar solamente la zona seleccionada.'),
                    onChanged: widget.zoneId == null ? null :
                        (value) => setDialog(() => globalScope = value),
                  ),
                  FutureBuilder<dynamic>(
                    key: ValueKey('estimate-$audience-${scopedZone ?? 'global'}'),
                    future: estimateFor(audience, scopedZone),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                          const Text('No se pudo contar a los destinatarios.'),
                          TextButton(
                              onPressed: () => setDialog(estimates.clear), child: const Text('Reintentar')),
                        ]);
                      }
                      if (!snapshot.hasData) return const LinearProgressIndicator();
                      final raw = snapshot.data;
                      if (raw is! Map || raw['will_receive'] is! num) {
                        return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                          const Text('No se pudo contar a los destinatarios.'),
                          TextButton(
                              onPressed: () => setDialog(estimates.clear), child: const Text('Reintentar')),
                        ]);
                      }
                      final estimate = raw is Map ? Map<String, dynamic>.from(raw)
                          : <String, dynamic>{};
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          'Usuarios Android: ${estimate['total'] ?? '—'}\n'
                          'Ya actualizados (no recibirán): ${estimate['updated'] ?? '—'}\n'
                          'Con versión anterior: ${estimate['outdated'] ?? '—'}\n'
                          'Sin versión registrada (recibirán, aún no informan su versión): ${estimate['unknown'] ?? '—'}\n'
                          'Recibirán el aviso: ${estimate['will_receive'] ?? '—'}'),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Solo cuentas de Producción. No se incluirán usuarios '
                    'del grupo de Prueba ni se enviará nada antes de confirmar.',
                    style: TextStyle(fontSize: 12),
                  ),
                ]),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar')),
              FutureBuilder<dynamic>(
                key: ValueKey('send-$audience-${scopedZone ?? 'global'}'),
                future: estimateFor(audience, scopedZone),
                builder: (context, snapshot) => FilledButton(
                  onPressed: snapshot.data is Map && (snapshot.data as Map)['will_receive'] is num
                      ? () => Navigator.pop(dialogContext, {'audience': audience, 'zone_id': scopedZone})
                      : null,
                  child: const Text('Enviar aviso ahora'),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted) return;
    // _call vuelve a marcarlo sin dejar hueco.
    busy = false;
    if (selected == null) return setState(() {});
    // Solo se envía a quienes necesitan actualizar (versión anterior o sin versión registrada).
    // Nada se envía hasta confirmar este diálogo.
    await _call('admin_send_app_update_push_v1', {
      'p_channel': 'production',
      'p_build_number': publishedRelease['build_number'],
      'p_audience': selected['audience'],
      'p_zone_id': selected['zone_id'],
    }, 'Aviso de actualización enviado a quienes necesitan actualizar. '
       'Verifica las entregas en Notificaciones / Avisos.');
  }

  Future<void> _open(String? value) async {
    if (value == null || value.isEmpty) return;
    final url = Uri.tryParse(value);
    if (url == null || (url.scheme != 'https')) return;
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      _message('No se pudo abrir el archivo.');
    }
  }

  static const _small = TextStyle(fontSize: 12, color: adminUiMuted);

  Widget _details(Map<String, dynamic> row, {bool compact = false}) {
    final sha = row['commit_sha']?.toString() ?? '';
    // Identificadores y huellas: útiles para revisión técnica, ocultos por defecto.
    final technical = <Widget>[
      if (row['id'] != null)
        SelectableText('Trabajo GitHub: ${row['id']}',
            style: const TextStyle(fontSize: 12)),
      if (sha.isNotEmpty)
        SelectableText('Versión del código: $sha',
            style: const TextStyle(fontSize: 12)),
      if (row['apk_sha256'] != null)
        SelectableText('Huella del APK: ${row['apk_sha256']}',
            style: const TextStyle(fontSize: 11)),
      if (row['aab_sha256'] != null)
        SelectableText('Huella del AAB: ${row['aab_sha256']}',
            style: const TextStyle(fontSize: 11)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!compact) ...[
          Text('Versión ${row['version_name']} · build ${row['build_number']} '
              '· ${friendlyStatus(row['status']?.toString() ?? '')}'),
          const SizedBox(height: 8),
        ],
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (row['apk_url'] != null)
            OutlinedButton.icon(
              onPressed: () => _open(row['apk_url']?.toString()),
              icon: const Icon(Icons.android),
              label: const Text('Probar APK real'),
            ),
          if (row['aab_url'] != null)
            OutlinedButton.icon(
              onPressed: () => _open(row['aab_url']?.toString()),
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Ver AAB'),
            ),
        ]),
        if (technical.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Text(
                  compact
                      ? 'Versión ${row['version_name']} · build ${row['build_number']} · Detalles técnicos'
                      : 'Detalles técnicos',
                  style: compact ? _small : const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              children: technical,
            ),
          ),
      ],
    );
  }


  Widget _versionBox(String label, String version, String detail) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: _small),
          Text(version, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: adminUiInk)),
          Text(detail, style: _small),
        ]),
      );

  Widget _step(String title, String detail, {required bool done, required bool current, List<Widget> buttons = const [], Widget? value}) =>
      AdminRow(
        leading: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (done ? svGreen : current ? const Color(0xFFD97706) : adminUiMuted).withValues(alpha: .12),
          ),
          child: Icon(
            done ? Icons.check_rounded : current ? Icons.schedule_rounded : Icons.more_horiz_rounded,
            size: 16,
            color: done ? svGreen : current ? const Color(0xFFD97706) : adminUiMuted,
          ),
        ),
        title: title,
        subtitle: detail,
        buttons: buttons,
        value: value,
      );

  /// Cómo se muestra el aviso dentro de la app para la versión de Play.
  String _noticeState(Map<String, dynamic>? build) {
    if (build == null) return '—';
    final saved = _savedDistribution('${build['id']}', 'production');
    if (saved?['is_current'] != true) return 'Apagado';
    return saved?['is_critical'] == true ? 'Obligatorio' : 'Con «Más tarde»';
  }

  @override
  Widget build(BuildContext context) {
    final row = candidate;
    final hasCandidate = row['id'] != null;
    final ready = row['status'] == 'ready';
    final certified = status['qa_certified'] == true;
    final approved = status['approved'] == true;
    final promoted = status['promoted'] == true;
    final candidateBuildNumber =
        int.tryParse(row['build_number']?.toString() ?? '');
    final storeBuildNumber =
        int.tryParse(status['production_store_build']?.toString() ?? '');
    final nextBuildNumber =
        int.tryParse(status['next_google_play_build']?.toString() ?? '');
    final buildNumberMatchesGate = candidateBuildNumber != null &&
        storeBuildNumber != null &&
        nextBuildNumber != null &&
        // Igual que el servidor: la candidata debe ser posterior a la de Play
        // y menor que el código reservado, que avanza al subir a Prueba
        // interna (la 175 con Play en 174 y reserva 176 es válida).
        candidateBuildNumber > storeBuildNumber &&
        candidateBuildNumber < nextBuildNumber &&
        nextBuildNumber >= storeBuildNumber + 1;
    final playSync = status['play_sync'] is Map
        ? Map<String, dynamic>.from(status['play_sync'] as Map)
        : <String, dynamic>{};
    final candidateAlreadyInPlay =
        candidateBuildNumber != null &&
        int.tryParse(playSync['build_number']?.toString() ?? '') ==
            candidateBuildNumber &&
        playSync['available_to_all'] == true;
    final nextCandidateVersion = row['version_name']?.toString() ??
        playSync['version_name']?.toString() ?? '—';
    // La candidata en curso es la que todavía no llegó a Play.
    final open = hasCandidate && !candidateAlreadyInPlay &&
        (storeBuildNumber == null || (candidateBuildNumber ?? 0) > storeBuildNumber);
    String? versionOf(Map<String, dynamic> m) =>
        '${m['build_number']}' == '$storeBuildNumber' ? m['version_name']?.toString() : null;
    final storeVersion = versionOf(playSync) ?? versionOf(publishedRelease) ?? '—';
    final storeDetail = 'build ${storeBuildNumber ?? '—'}'
        '${'${playSync['build_number']}' != '$storeBuildNumber' ? '' : playSync['available_to_all'] == true ? ' · 100 %' : ' · ${playSync['status'] ?? 'en reparto'}'}';
    final noticeBuild = this.noticeBuild;
    final internalBuild = this.internalBuild;
    final pending = internalBuild != null &&
        _buildOf(internalBuild) > _buildOf(publishedRelease);
    final syncTime = playSync['observed_at']?.toString();
    final failedFirst = error != null && status.isEmpty;

    return AdminModulePage(onRefresh: _refresh, children: [
      if (!canManage)
        const AdminCard(title: 'Solo lectura', children: [
          Text('Tu cuenta no tiene permiso para administrar publicaciones Android.', style: _small),
        ]),
      if (error != null)
        AdminCard(
          title: 'No se pudieron cargar las versiones',
          trailing: TextButton(onPressed: _refresh, child: const Text('Reintentar')),
          children: [Text(error!, style: const TextStyle(color: svRed))],
        ),
      if (loading) const LinearProgressIndicator(),
      if (!failedFirst && !(loading && status.isEmpty)) ...[
        AdminCard(
          title: 'App Express',
          subtitle: 'La misma para clientes y conductores',
          trailing: IconButton(
            tooltip: 'Actualizar estado',
            onPressed: busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
          children: [
            Row(children: [
              Expanded(child: _versionBox('En Google Play', storeVersion, storeDetail)),
              const SizedBox(width: 10),
              Expanded(
                child: _versionBox(
                  'Siguiente',
                  nextCandidateVersion,
                  open
                      ? 'build ${candidateBuildNumber ?? '—'} · ${friendlyStatus(row['status']?.toString() ?? '')}'
                      : 'build ${nextBuildNumber ?? '—'} · sin crear',
                ),
              ),
            ]),
            const SizedBox(height: 6),
            _step('Crear la versión', '', done: open, current: !open,
                // Va a la derecha también en el teléfono.
                value: AdminSmallButtons(
                  child: Tooltip(
                    message: 'Preparar candidata $nextCandidateVersion + build ${nextBuildNumber ?? '—'}',
                    child: FilledButton(onPressed: canManage && !busy ? _queue : null, child: const Text('Crear')),
                  ),
                )),
            _step('Probarla en un teléfono', 'Se descarga el APK', done: open && certified, current: open && !certified, buttons: [
              if (row['apk_url'] != null)
                OutlinedButton(onPressed: () => _open(row['apk_url']?.toString()), child: const Text('Probar APK real')),
              if (hasCandidate)
                OutlinedButton(
                  onPressed: canManage && !busy && ready && !promoted ? _certify : null,
                  child: const Text('Registrar pruebas Android'),
                ),
            ]),
            _step('Aprobarla', '', done: open && approved, current: open && certified && !approved, buttons: [
              if (hasCandidate)
                OutlinedButton(
                  onPressed: canManage && !busy && certified && !approved && !promoted && buildNumberMatchesGate
                      ? _approve
                      : null,
                  child: const Text('Aprobar'),
                ),
            ]),
            _step('Subirla a Producción', 'Google Play la reparte', done: open && promoted, current: open && approved && !promoted, buttons: [
              if (hasCandidate)
                FilledButton(
                  onPressed: canManage && !busy && approved && !promoted && buildNumberMatchesGate ? _promote : null,
                  child: const Text('Promover APK/AAB'),
                ),
            ]),
            if (hasCandidate) ...[
              const SizedBox(height: 8),
              if (row['status'] == 'queued') ...[
                const Text(
                  'La candidata está en cola. En GitHub Actions, selecciona la rama exacta que contiene el '
                  'código candidato, pega el UUID de «Detalles técnicos» y escribe AUTORIZO APK+AAB PRUEBAS INTERNAS.',
                  style: _small,
                ),
                TextButton.icon(
                  onPressed: canManage && !busy
                      ? () => _open('https://github.com/jorge2610g/Expressdelivery/actions/workflows/build-android.yml')
                      : null,
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Abrir autorización de build en GitHub'),
                ),
              ],
              if (verification['qa_notes'] != null) Text('Evidencia: ${verification['qa_notes']}', style: _small),
              const SizedBox(height: 6),
              Text(
                !canManage
                    ? 'Tu cuenta no tiene permiso para cambiar el estado de esta candidata.'
                    : !ready
                        ? 'Registra pruebas cuando la compilación esté lista.'
                        : !certified
                            ? 'Registra las pruebas realizadas para habilitar “Aprobar”.'
                            : candidateAlreadyInPlay
                                ? 'Google Play ya confirmó esta versión en Producción. No vuelvas a aprobarla ni promoverla; configura el aviso en «Aviso y actualización crítica».'
                                : !buildNumberMatchesGate
                                    ? 'Aprobación detenida: esta candidata es build ${candidateBuildNumber ?? '—'}, Play figura en ${storeBuildNumber ?? '—'} y el código reservado es ${nextBuildNumber ?? '—'}: la candidata debe ser mayor que Play y menor que el reservado. Sincroniza el estado real de Play antes de aprobar o promover.'
                                    : !approved
                                        ? 'Aprueba la candidata después de certificar las pruebas para habilitar “Promover APK/AAB”.'
                                        : promoted
                                            ? 'La candidata ya fue promovida en el flujo del Admin; eso no publica automáticamente en Google Play.'
                                            : 'La aprobación y promoción son pasos separados. Promover no publica automáticamente en Google Play.',
                style: _small,
              ),
              const SizedBox(height: 8),
              _details(row),
            ],
            InkWell(
              onTap: () => setState(() => _howOpen = !_howOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  const Expanded(
                    child: Text('Cómo funciona',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk)),
                  ),
                  Icon(_howOpen ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
                      size: 20, color: adminUiMuted),
                ]),
              ),
            ),
            if (_howOpen)
              const Text(
                'Probar la APK firmada y registrar las pruebas antes de promover ese mismo AAB a Producción. '
                'El flujo unificado genera APK + AAB del mismo commit. La autorización en GitHub ejecuta la '
                'compilación, deja la APK descargable para QA y carga el mismo AAB a la pista Internal. '
                'No se publica en Producción.',
                style: _small,
              ),
          ],
        ),
        AdminCard(title: 'Avisar que hay una versión nueva', children: [
          AdminInfoGrid([
            ('Aviso en la app', _noticeState(noticeBuild)),
            ('Versión avisada', publishedRelease['version_name']?.toString() ?? '—'),
          ]),
          if (pending) ...[
            const SizedBox(height: 12),
            Text(
              'Última versión subida a Prueba interna: Express '
              '${internalBuild['version_name']} · Build ${internalBuild['build_number']}.',
              style: _small,
            ),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: canManage && !busy
                  ? () => _confirmPlayRelease(internalBuild)
                  : null,
              icon: const Icon(Icons.verified_rounded, size: 18),
              label: const Text('Ya está en Play Store: lanzar crítica'),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (widget.canNotify) OutlinedButton.icon(
              onPressed: canManage && !busy && publishedRelease['build_number'] != null
                  ? _announcePublishedRelease
                  : null,
              icon: const Icon(Icons.campaign_rounded, size: 18),
              label: const Text('Enviar aviso'),
            ),
            OutlinedButton.icon(
              onPressed: canManage && !busy && noticeBuild != null ? () => _configureDistribution(noticeBuild) : null,
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('Aviso y actualización crítica'),
            ),
            if (noticeBuild?['aab_url'] != null)
              TextButton(onPressed: () => _open(noticeBuild!['aab_url']?.toString()), child: const Text('Ver AAB')),
          ]),
          const SizedBox(height: 8),
          Text(
            noticeBuild == null
                ? 'No se encontró una versión firmada y verificada en Google Play Producción.'
                : 'Distribución de actualizaciones · Producción: Express ${noticeBuild['version_name']} · '
                    'Build ${noticeBuild['build_number']}. No modifica Google Play ni envía avisos al teléfono.',
            style: _small,
          ),
          if (open && noticeBuild != null)
            Text(
              'La $nextCandidateVersion todavía no está en Producción. Cuando Google Play la confirme, '
              'aquí podrás hacerla crítica.',
              style: _small,
            ),
          if (syncTime != null)
            Text(
              'Play sincronizado ${DateTime.tryParse(syncTime)?.toLocal().toString().substring(0, 16) ?? syncTime}',
              style: _small,
            ),
        ]),
        AdminCard(title: 'Publicaciones de Producción', children: [
          if (releases.isEmpty) const Text('Aún no hay APK/AAB promovidos y listos.', style: _small),
          for (final release in releases) ...[
            _details(release, compact: true),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: !busy && _isCertifiedPromotion(release) ? () => _publish(release) : null,
              icon: const Icon(Icons.cloud_upload_outlined, size: 18),
              label: const Text('Registrar versión disponible en Play Store'),
            ),
            const Divider(),
          ],
        ]),
      ],
    ]);
  }
}
