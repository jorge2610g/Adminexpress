import 'package:flutter/material.dart';

import 'admin_app_download_links.dart';
import 'admin_auto_approval_section.dart';
import 'admin_document_review_section.dart';
import 'admin_control_sections.dart' show AdminSocialLinksSettingsCard;
import 'admin_module_ui.dart';
import 'admin_rules.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

typedef AdminSettingsRpc = Future<dynamic> Function(String name, Map<String, dynamic>? params);

/// Ajustes que valen para todas las ciudades y para Prueba. Al guardar se vuelve a leer
/// lo que hay en el servidor y solo se cambia lo que se tocó: el resto queda como estaba.
class AdminGlobalSettings {
  AdminGlobalSettings([AdminSettingsRpc? rpc]) : _rpc = rpc ?? ((n, p) => supabase.rpc(n, params: p));

  final AdminSettingsRpc _rpc;

  Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(await _rpc('admin_settings_get', null) as Map);

  static const _dispatchKeys = [
    'currency', 'min_ride_fare', 'min_delivery_fare', 'commission_percent', 'service_radius_km', //
    'allow_cash', 'allow_card', 'allow_wallet', 'ride_enabled', 'delivery_enabled', 'dispatch_mode',
    'dispatch_radius_km', 'offer_timeout_seconds', 'progressive_radius_step_km', 'timezone', 'default_country',
    'support_phone', 'support_whatsapp',
  ];
  static const _appKeys = [
    'allow_pagorut', 'allow_mercadopago', 'allow_santander', 'allow_mach', 'allow_tenpo', //
    'search_timeout_seconds', 'request_visible_seconds', 'scheduled_rides_enabled',
    'scheduled_publish_before_minutes', 'max_driver_request_radius_km', 'max_visible_requests_driver',
    'allow_counteroffers', 'min_driver_offer', 'max_driver_offer', 'chat_enabled', 'calls_enabled',
    'share_trip_enabled', 'sos_enabled', 'saved_places_enabled', 'ratings_enabled', 'rating_comment_enabled',
    'rating_min', 'rating_max', 'maintenance_mode', 'maintenance_message', 'minimum_app_version',
  ];

  Future<void> save(Map<String, dynamic> patch) async {
    final row = await load();
    final next = {...row, ...patch};
    bool changed(Iterable<String> keys) => keys.any((k) => patch.containsKey(k) && patch[k] != row[k]);
    Map<String, dynamic> params(List<String> keys) => {for (final k in keys) 'p_$k': next[k]};
    if (changed(const ['fixed_dispatch_seconds'])) {
      await _rpc('admin_fixed_dispatch_seconds_set_v1', {'p_seconds': next['fixed_dispatch_seconds']});
    }
    if (changed(_dispatchKeys)) await _rpc('admin_settings_update', params(_dispatchKeys));
    if (changed(_appKeys)) await _rpc('admin_advanced_settings_update', params(_appKeys));
  }
}

/// Número de una regla global, con sus límites (los mismos que aplica el servidor).
class AdminRuleNumber {
  const AdminRuleNumber(this.key, this.label, this.help, this.min, this.max, {this.decimals = false});

  final String key;
  final String label;
  final String help;
  final num min;
  final num max;
  final bool decimals;

  /// Devuelve el número o lanza un texto que se puede mostrar tal cual.
  num read(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    final num? value = decimals ? num.tryParse(text) : int.tryParse(text);
    if (value == null || value < min || value > max) throw '$label: escribe un número entre $min y $max.';
    return value;
  }
}

const adminSearchNumbers = [
  AdminRuleNumber('search_timeout_seconds', 'Búsqueda · segundos',
      '', 30, 1800),
  AdminRuleNumber('max_driver_request_radius_km', 'Distancia · km',
      '', 1, 100, decimals: true),
];
const adminProgressiveNumbers = [
  AdminRuleNumber('dispatch_radius_km', 'Empieza a · km', '', 1, 100, decimals: true),
  AdminRuleNumber('progressive_radius_step_km', 'Amplía cada vez · km', '', 0.1, 100, decimals: true),
];
const adminFixedNumbers = [
  AdminRuleNumber('fixed_dispatch_seconds', 'Segundos para aceptar',
      'Entre 10 y 120.', 10, 120),
];
const adminOfferNumbers = [
  AdminRuleNumber('request_visible_seconds', 'Solicitud · segundos', '', 30, 1800),
  AdminRuleNumber('offer_timeout_seconds', 'Oferta · segundos', '', 10, 600),
  AdminRuleNumber('max_visible_requests_driver', 'Solicitudes a la vez', '', 1, 100),
  AdminRuleNumber('min_driver_offer', 'Oferta mínima', '', 0, 100000000, decimals: true),
  AdminRuleNumber('max_driver_offer', 'Oferta máxima', 'No se aplica en Chile.', 0, 100000000,
      decimals: true),
];
const adminScheduledNumbers = [
  AdminRuleNumber('scheduled_publish_before_minutes', 'Avisar a conductores · minutos antes', '', 5, 1440),
];

typedef _FormBuilder = List<Widget> Function(_AdminSettingsFormState form);

/// Formulario de ajustes globales con un solo botón Guardar.
class AdminSettingsForm extends StatefulWidget {
  const AdminSettingsForm({
    super.key,
    required this.canEdit,
    this.numbers = const [],
    this.toggles = const {},
    this.texts = const [],
    this.confirm,
    this.settings,
    required this.builder,
  });

  final bool canEdit;
  final List<AdminRuleNumber> numbers;

  /// Interruptor y su valor si el servidor no trae ninguno.
  final Map<String, bool> toggles;
  final List<String> texts;
  final Future<bool> Function(BuildContext context, Map<String, dynamic> before, Map<String, dynamic> patch)? confirm;
  final AdminGlobalSettings? settings;
  final _FormBuilder builder;

  @override
  State<AdminSettingsForm> createState() => _AdminSettingsFormState();
}

class _AdminSettingsFormState extends State<AdminSettingsForm> {
  late final AdminGlobalSettings _settings = widget.settings ?? AdminGlobalSettings();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, bool> _toggles = {};
  Map<String, dynamic> _row = const {};
  String dispatchMode = 'broadcast';
  bool _loading = true;
  bool _saving = false;
  Object? _error;

  bool get editable => widget.canEdit && !_saving;
  bool value(String key) => _toggles[key]!;

  @override
  void initState() {
    super.initState();
    for (final k in [...widget.numbers.map((n) => n.key), ...widget.texts]) {
      _fields[k] = TextEditingController();
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final row = await _settings.load();
      if (!mounted) return;
      setState(() {
        _row = row;
        for (final e in _fields.entries) {
          e.value.text = row[e.key]?.toString() ?? '';
        }
        for (final e in widget.toggles.entries) {
          _toggles[e.key] = row[e.key] is bool ? row[e.key] as bool : e.value;
        }
        dispatchMode = row['dispatch_mode'] == 'progressive' ? 'progressive' : 'broadcast';
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> save() async {
    final patch = <String, dynamic>{};
    try {
      for (final n in widget.numbers) {
        final raw = _fields[n.key]!.text;
        // Lo que nadie tocó no se valida ni se manda.
        if (raw != (_row[n.key]?.toString() ?? '')) patch[n.key] = n.read(raw);
      }
      final low = patch['min_driver_offer'] ?? _row['min_driver_offer'];
      final high = patch['max_driver_offer'] ?? _row['max_driver_offer'];
      if ((patch.containsKey('min_driver_offer') || patch.containsKey('max_driver_offer')) &&
          low is num && high is num && high < low) {
        throw 'La oferta máxima no puede ser menor que la mínima.';
      }
    } catch (e) {
      return _snack('$e');
    }
    for (final k in widget.texts) {
      if (_fields[k]!.text.trim() != (_row[k]?.toString() ?? '')) patch[k] = _fields[k]!.text.trim();
    }
    for (final e in _toggles.entries) {
      if (e.value != _row[e.key]) patch[e.key] = e.value;
    }
    if (widget.numbers.any((n) => n.key == 'dispatch_radius_km')) {
      final before = _row['dispatch_mode'] == 'progressive' ? 'progressive' : 'broadcast';
      if (dispatchMode != before) patch['dispatch_mode'] = dispatchMode;
    }
    if (patch.isEmpty) return _snack('No hay cambios para guardar.');
    final ask = widget.confirm;
    if (ask != null && !await ask(context, _row, patch)) return;
    if (!mounted) return;
    setState(() => _saving = true);
    try {
      await _settings.save(patch);
      await _load();
      if (mounted) _snack('Cambios guardados.');
    } catch (e) {
      if (mounted) _snack('No se pudo guardar: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget text(String key, String label, {int lines = 1}) => TextField(
        key: ValueKey('setting-$key'),
        controller: _fields[key],
        enabled: editable,
        minLines: lines,
        maxLines: lines + 2,
        decoration: InputDecoration(labelText: label),
      );

  Widget numbers(List<AdminRuleNumber> items) => LayoutBuilder(builder: (context, box) {
        final columns = items.length == 1 || box.maxWidth < 420 ? 1 : box.maxWidth < 820 ? 2 : 3;
        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(spacing: 12, runSpacing: 14, children: [
          for (final n in items)
            SizedBox(
              width: width,
              child: TextField(
                key: ValueKey('setting-${n.key}'),
                controller: _fields[n.key],
                enabled: editable,
                keyboardType: TextInputType.numberWithOptions(decimal: n.decimals),
                decoration: InputDecoration(
                    labelText: n.label, helperText: n.help.isEmpty ? null : n.help, helperMaxLines: 3),
              ),
            ),
        ]);
      });

  Widget toggle(String key, String title, [String help = '']) => AdminRuleSwitchRow(
        key: ValueKey('setting-$key'),
        title: title,
        help: help,
        value: _toggles[key]!,
        showState: false,
        onChanged: editable ? (v) => setState(() => _toggles[key] = v) : null,
      );

  Widget dispatch() => AdminDropdownField<String>(
        initialValue: dispatchMode,
        decoration: InputDecoration(
          labelText: 'Cómo se reparte un viaje con ofertas',
          helperText: dispatchMode == 'progressive'
              ? 'Empieza cerca y va ampliando si nadie oferta.'
              : 'Les llega a todos a la vez.',
        ),
        items: const [
          DropdownMenuItem(value: 'broadcast', child: Text('A todos los conductores cercanos')),
          DropdownMenuItem(value: 'progressive', child: Text('Primero los más cercanos')),
        ],
        onChanged: editable ? (v) => setState(() => dispatchMode = v ?? dispatchMode) : null,
      );

  Widget saveButton() => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const ValueKey('settings-save'),
            onPressed: editable ? save : null,
            icon: _saving
                ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined, size: 18),
            label: const Text('Guardar'),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return AdminRuleCard(title: 'No se pudieron cargar los ajustes', children: [
        Text(friendlyError(_error)),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Reintentar')),
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.builder(this));
  }
}

EdgeInsets _pagePadding(BuildContext context) => EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 12 : 22);


/// Configuración: solo lo que afecta a toda la app.
class AdminConfigurationPage extends StatefulWidget {
  const AdminConfigurationPage({super.key, required this.canEdit, required this.showLog, this.settings, this.rules});

  final bool canEdit;

  /// El registro solo lo entrega el servidor a los administradores centrales.
  final bool showLog;
  final AdminGlobalSettings? settings;
  final AdminRulesController? rules;

  @override
  State<AdminConfigurationPage> createState() => _AdminConfigurationPageState();
}

class _AdminConfigurationPageState extends State<AdminConfigurationPage> {
  late final AdminRulesController _rules = widget.rules ?? AdminRulesController();

  @override
  void initState() {
    super.initState();
    if (widget.showLog) _rules.load();
  }

  @override
  void dispose() {
    if (widget.rules == null) _rules.dispose();
    super.dispose();
  }

  Future<bool> _confirm(BuildContext context, Map<String, dynamic> before, Map<String, dynamic> patch) async {
    if (patch['maintenance_mode'] != true) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('¿Bloquear la app?'),
            content: const Text(
                'Pasajeros, conductores y cuentas de Prueba de todas las ciudades verán el mensaje y no podrán usar Express hasta que lo apagues.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
              FilledButton(
                key: const ValueKey('maintenance-confirm'),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD92D20)),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Bloquear la app'),
              ),
            ],
          ),
        ) ==
        true;
  }

  String _date(Object? iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  String _where(Map<String, dynamic> l) {
    final place = l['scope_zone_name'] ?? l['scope_country_code'];
    final env = switch (l['scope_environment']) { 'preview' => 'Prueba', 'production' => 'Producción', _ => null };
    return [l['enabled'] == true ? 'Encendido' : 'Apagado', if (place != null) '$place', if (env != null) env, '${l['who']}']
        .join(' · ');
  }

  @override
  Widget build(BuildContext context) => ListView(padding: _pagePadding(context), children: [
        AdminSettingsForm(
          canEdit: widget.canEdit,
          settings: widget.settings,
          toggles: const {'maintenance_mode': false},
          texts: const ['maintenance_message'],
          confirm: _confirm,
          builder: (form) => [
            AdminRuleCard(
              title: 'Modo mantenimiento',
              subtitle: 'Bloquea la app a todos mientras arreglas algo.',
              trailing: AdminStatusPill(
                label: form._row['maintenance_mode'] == true ? 'App bloqueada' : 'Operación normal',
                color: form._row['maintenance_mode'] == true ? const Color(0xFFD92D20) : const Color(0xFF14804A),
              ),
              children: [
                form.toggle('maintenance_mode', 'Modo mantenimiento', 'Úsalo solo en una emergencia.'),
                const SizedBox(height: 6),
                form.text('maintenance_message', 'Mensaje que verán', lines: 2),
                form.saveButton(),
              ],
            ),
          ],
        ),
        if (widget.showLog)
          ListenableBuilder(
            listenable: _rules,
            builder: (context, _) => AdminRuleCard(
              title: 'Últimos cambios',
              subtitle: 'Quién encendió o apagó cada función.',
              children: [
                if (_rules.error != null) ...[
                  Text('No se pudo cargar: ${friendlyError(_rules.error)}'),
                  TextButton(onPressed: _rules.load, child: const Text('Reintentar')),
                ] else if (!_rules.loaded)
                  const LinearProgressIndicator()
                else if (_rules.log.isEmpty)
                  const Text('Todavía no hay cambios.')
                else
                  for (final l in _rules.log)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const AdminIconTile(icon: Icons.history_rounded),
                      title: Text(adminRuleTitle('${l['switch_key']}'),
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(_where(l)),
                      trailing: Text(_date(l['created_at']), style: const TextStyle(color: adminUiMuted)),
                    ),
              ],
            ),
          ),
      ]);
}

/// Reglas de viajes › Búsqueda y ofertas.
class AdminSearchRulesPage extends StatelessWidget {
  const AdminSearchRulesPage({super.key, required this.canEdit, this.settings});

  final bool canEdit;
  final AdminGlobalSettings? settings;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AdminSettingsForm(
          canEdit: canEdit,
          settings: settings,
          numbers: const [
            ...adminSearchNumbers,
            ...adminProgressiveNumbers,
            ...adminFixedNumbers,
            ...adminOfferNumbers,
          ],
          builder: (form) => [
            AdminRuleCard(title: 'Buscar conductor', subtitle: 'Para todas las ciudades.', children: [
              form.numbers(adminSearchNumbers),
              const SizedBox(height: 14),
              form.dispatch(),
              if (form.dispatchMode == 'progressive') ...[
                const SizedBox(height: 14),
                form.numbers(adminProgressiveNumbers),
              ],
            ]),
            AdminRuleCard(
              title: 'Precio fijo',
              subtitle: 'Se ofrece a un conductor a la vez.',
              children: [form.numbers(adminFixedNumbers)],
            ),
            AdminRuleCard(title: 'Con ofertas', children: [form.numbers(adminOfferNumbers), form.saveButton()]),
          ],
        ),
      ]);
}

/// Lista «viajes a la vez por pasajero»: el interruptor va aparte, por ciudad.
class AdminExtraTripsMax extends StatefulWidget {
  const AdminExtraTripsMax({super.key, required this.rules, required this.canEdit});

  final AdminRulesController rules;
  final bool canEdit;

  @override
  State<AdminExtraTripsMax> createState() => _AdminExtraTripsMaxState();
}

class _AdminExtraTripsMaxState extends State<AdminExtraTripsMax> {
  int? _max;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final row = await AdminGlobalSettings().load();
      if (mounted) setState(() => _max = (row['extra_moto_trips_max'] as num?)?.toInt() ?? 3);
    } catch (_) {}
  }

  Future<void> _save(int value) async {
    setState(() => _saving = true);
    try {
      // Esta función también escribe el interruptor de Prueba: se le manda como está.
      await supabase.rpc('admin_extra_moto_trips_set_v1', params: {
        'p_enabled': widget.rules.enabled('extra_moto_trips_enabled', 'preview', null),
        'p_max': value,
        'p_preview_only': null,
      });
      if (mounted) setState(() => _max = value);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => _max == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: AdminDropdownField<int>(
            initialValue: _max!.clamp(2, 5),
            decoration: const InputDecoration(labelText: 'Viajes a la vez por pasajero (todas las ciudades)'),
            items: [for (final v in const [2, 3, 4, 5]) DropdownMenuItem(value: v, child: Text('$v'))],
            onChanged: widget.canEdit && !_saving ? (v) => v == null ? null : _save(v) : null,
          ),
        );
}

List<Widget> adminScheduledForm({required bool canEdit}) => [
      AdminSettingsForm(
        canEdit: canEdit,
        numbers: adminScheduledNumbers,
        toggles: const {'scheduled_rides_enabled': true},
        builder: (form) => [
          AdminRuleCard(title: 'Viajes programados', subtitle: 'Vale para todas las ciudades y para Prueba.', children: [
            form.toggle('scheduled_rides_enabled', 'Permitir viajes programados'),
            form.numbers(adminScheduledNumbers),
            form.saveButton(),
          ]),
        ],
      ),
    ];

List<Widget> adminTripForm({required bool canEdit}) => [
      AdminSettingsForm(
        canEdit: canEdit,
        toggles: const {'share_trip_enabled': true, 'ratings_enabled': true, 'rating_comment_enabled': true},
        builder: (form) => [
          AdminRuleCard(title: 'Todas las ciudades', subtitle: 'También cambia las cuentas de Prueba.', children: [
            form.toggle('share_trip_enabled', 'Compartir viaje', 'Enlace para que un familiar siga el viaje.'),
            form.toggle('ratings_enabled', 'Calificaciones', 'Estrellas al terminar.'),
            form.toggle('rating_comment_enabled', 'Comentario en la calificación'),
            form.saveButton(),
          ]),
        ],
      ),
    ];

/// Reglas de viajes › Durante el viaje.
class AdminTripRulesPage extends StatefulWidget {
  const AdminTripRulesPage({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.canEdit,
    this.allowPreview = true,
  });

  final String channel;
  final String? zoneId;
  final bool canEdit;
  final bool allowPreview;

  @override
  State<AdminTripRulesPage> createState() => _AdminTripRulesPageState();
}

class _AdminTripRulesPageState extends State<AdminTripRulesPage> {
  final AdminRulesController _rules = AdminRulesController();

  @override
  void dispose() {
    _rules.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminRulesPage(
        embedded: true,
        icon: Icons.route_rounded,
        title: 'Durante el viaje',
        subtitle: 'Cómo se hablan pasajero y conductor, y qué pueden hacer.',
        channel: widget.channel,
        zoneId: widget.zoneId,
        canEdit: widget.canEdit,
        allowPreview: widget.allowPreview,
        controller: _rules,
        showPlaceNote: false,
        groups: [
          AdminRuleGroup(
              'Durante el viaje',
              [
                'zego_calls_enabled',
                'stream_calls_enabled',
                'call_normal_enabled',
                'call_whatsapp_enabled',
                'auto_trip_messages_enabled',
                'extra_moto_trips_enabled',
                AdminExtraTripsMax(rules: _rules, canEdit: widget.canEdit),
              ],
              subtitle: 'Cómo se hablan pasajero y conductor, y qué pueden hacer.'),
        ],
        after: (_, __, ___) => adminTripForm(canEdit: widget.canEdit),
      );
}

/// Qué hace el sistema con un conductor nuevo y quién lee su carné, en la ciudad elegida.
class AdminApprovalModeCard extends StatelessWidget {
  const AdminApprovalModeCard({
    super.key,
    required this.rules,
    required this.environment,
    required this.zoneId,
    required this.canEdit,
    this.reader = false,
  });

  /// true: quién lee el carné; false: qué hace con un conductor nuevo.
  final bool reader;
  final AdminRulesController rules;
  final String environment;
  final String? zoneId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    bool on(String k) => rules.enabled(k, environment, zoneId);
    final mode = !on('auto_approval_shadow_enabled') ? 'none' : on('auto_approval_real_enabled') ? 'real' : 'shadow';
    Future<void> set(Map<String, bool> values) async {
      try {
        await rules.set(environment, zoneId, values);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('No se pudo guardar: ${friendlyError(e)}')));
        }
      }
    }

    final editable = canEdit && !rules.busy;
    if (!reader) {
      return AdminDropdownField<String>(
        key: ValueKey('approval-$mode-$environment-$zoneId'),
        initialValue: mode,
        decoration: const InputDecoration(
          labelText: 'Qué hace el sistema con un conductor nuevo',
          helperText: 'Con cualquier duda lo deja aquí, en Pendientes. Nunca rechaza solo. Necesita «Leer carnés y licencias».',
          helperMaxLines: 3,
        ),
        items: const [
          DropdownMenuItem(value: 'real', child: Text('Lo aprueba si todo coincide')),
          DropdownMenuItem(value: 'shadow', child: Text('Solo anota lo que haría')),
          DropdownMenuItem(value: 'none', child: Text('Nada: lo aprueba una persona')),
        ],
        onChanged: editable
            ? (v) => set({'auto_approval_shadow_enabled': v != 'none', 'auto_approval_real_enabled': v == 'real'})
            : null,
      );
    }
    return AdminRuleCard(title: 'Quién lee el carné', children: [
      AdminDropdownField<bool>(
        key: ValueKey('reader-${on('didit_id_reader_enabled')}-$environment-$zoneId'),
        initialValue: on('didit_id_reader_enabled'),
        decoration: const InputDecoration(helperText: 'Didit cobra US\$ 0,20 y solo entra en emergencias: si el carné sigue dudoso tras 2 repeticiones o Gemini no responde.'),
        items: const [
          DropdownMenuItem(value: true, child: Text('Gemini, y Didit en emergencias')),
          DropdownMenuItem(value: false, child: Text('Solo Gemini')),
        ],
        onChanged: editable ? (v) => set({'didit_id_reader_enabled': v == true}) : null,
      ),
    ]);
  }
}

/// Conductores nuevos de Chile: carnet y selfie con Socure o fotos a mano. No sale en ciudades de otro país.
class AdminSocureModeCard extends StatelessWidget {
  const AdminSocureModeCard({
    super.key,
    required this.rules,
    required this.environment,
    required this.zoneId,
    required this.canEdit,
  });

  static const switchKey = 'socure_docv_enabled';

  final AdminRulesController rules;
  final String environment;
  final String? zoneId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    if (zoneId != null &&
        !rules.zones.any((z) => '${z['id']}' == zoneId && '${z['country_code']}'.toUpperCase() == 'CL')) {
      return const SizedBox.shrink();
    }
    final on = rules.enabled(switchKey, environment, zoneId);
    final ready = rules.enabled('auto_approval_shadow_enabled', environment, zoneId) &&
        rules.enabled('doc_review_shadow_enabled', environment, zoneId);
    return AdminRuleCard(title: 'Verificar identidad en Chile', children: [
      AdminDropdownField<bool>(
        key: ValueKey('socure-$on-$environment-$zoneId'),
        initialValue: on,
        decoration: InputDecoration(
          helperText: on && !ready
              ? 'Socure todavía no funciona aquí: enciende también «Leer carnés y licencias» y la aprobación del sistema.'
              : 'Si Socure falla o se acaba su crédito, el conductor sube las fotos a mano.',
          helperMaxLines: 3,
        ),
        items: const [
          DropdownMenuItem(value: true, child: Text('Socure')),
          DropdownMenuItem(value: false, child: Text('Fotos a mano')),
        ],
        onChanged: canEdit && !rules.busy
            ? (v) async {
                try {
                  await rules.set(environment, zoneId, {switchKey: v == true});
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('No se pudo guardar: ${friendlyError(e)}')));
                  }
                }
              }
            : null,
      ),
    ]);
  }
}

class AdminAutoApprovalPage extends StatelessWidget {
  const AdminAutoApprovalPage({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.canEdit,
    this.onOpenDriver,
  });

  final String channel;
  final String? zoneId;
  final bool canEdit;
  final ValueChanged<String>? onOpenDriver;

  @override
  Widget build(BuildContext context) => AdminRulesPage(
        icon: Icons.verified_user_outlined,
        // Como la maqueta: sin título (ya lo dice la pestaña) ni nota.
        title: '',
        subtitle: '',
        showPlaceNote: false,
        channel: channel,
        zoneId: zoneId,
        canEdit: canEdit,
        groups: [
          AdminRuleGroup('', const ['doc_review_shadow_enabled', 'doc_review_enforce_enabled', 'driver_photo_quality_enabled'],
              head: (context, rules, environment) => [
                    AdminApprovalModeCard(rules: rules, environment: environment, zoneId: zoneId, canEdit: canEdit),
                    const SizedBox(height: 8),
                  ]),
        ],
        after: (context, rules, environment) => [
          AdminApprovalModeCard(rules: rules, environment: environment, zoneId: zoneId, canEdit: canEdit, reader: true),
          AdminSocureModeCard(rules: rules, environment: environment, zoneId: zoneId, canEdit: canEdit),
          AdminAutoApprovalSection(zoneId: zoneId, onOpenDriver: onOpenDriver),
          AdminDocumentReviewSection(toolsOnly: true, canEdit: canEdit),
        ],
      );
}

/// Redes y descarga: botones de redes del menú y QR de descarga.
class AdminLinksPage extends StatelessWidget {
  const AdminLinksPage({super.key, required this.canEdit, this.zoneId, this.operator = false});

  /// Operador de zona: solo las redes de su ciudad; el QR solo se mira.
  final bool operator;

  final bool canEdit;

  /// Ciudad elegida arriba. Las redes son por ciudad; el QR de descarga es uno solo.
  final String? zoneId;

  @override
  Widget build(BuildContext context) => AdminModulePage(children: [
        AdminSocialLinksSettingsCard(canEdit: canEdit, zoneId: zoneId, zoneOnly: operator),
        AdminAppDownloadLinksCard(canEdit: canEdit && !operator),
      ]);
}
