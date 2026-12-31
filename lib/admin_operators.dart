import 'dart:async';

import 'package:flutter/material.dart';

import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_operator_permissions.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

List<Map<String, dynamic>> _rows(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
}

String _roleLabel(String role) => switch (role) {
      'operator' => 'Operador de zona',
      'super_admin' => 'Administrador central',
      'zone_monitor' => 'Monitor de zona',
      _ => role,
    };

String _userName(Map<String, dynamic> row) {
  final name = (row['full_name'] ?? '').toString().trim();
  final email = (row['email'] ?? '').toString().trim();
  return name.isNotEmpty ? name : (email.isNotEmpty ? email : 'Cuenta sin nombre');
}

String _userLabel(Map<String, dynamic> row) {
  final name = (row['full_name'] ?? '').toString().trim();
  final email = (row['email'] ?? '').toString().trim();
  if (name.isNotEmpty && email.isNotEmpty) return '$name · $email';
  if (name.isNotEmpty) return name;
  if (email.isNotEmpty) return email;
  return 'Cuenta sin nombre';
}

String _zoneLabel(Map<String, dynamic> row) {
  final zone = (row['zone_name'] ?? row['name'] ?? '').toString();
  final country = (row['country'] ?? '').toString();
  return [zone, country].where((value) => value.isNotEmpty).join(' · ');
}

/// Los módulos se guardan tal cual están; los permisos los recalcula el servidor.
List<String> _modulesOf(Map<String, dynamic> row) =>
    row['allowed_modules'] is List ? (row['allowed_modules'] as List).map((e) => e.toString()).toList() : const [];

/// Permisos guardados; una cuenta antigua sin ellos ve lo que sus módulos ya le dan.
Set<String> _permissionsOf(Map<String, dynamic> row, List<OperatorPermission> catalog) =>
    row['allowed_permissions'] is List && (row['allowed_permissions'] as List).isNotEmpty
        ? (row['allowed_permissions'] as List).map((e) => e.toString()).toSet()
        : operatorViewPermissionsFor(_modulesOf(row), catalog);

typedef OperatorRpc = Future<dynamic> Function(String name, Map<String, dynamic> params);

/// Crea la cuenta nueva en el servidor y devuelve su respuesta.
typedef OperatorCreate = Future<dynamic> Function(Map<String, dynamic> body);

Future<dynamic> _serverRpc(String name, Map<String, dynamic> params) =>
    params.isEmpty ? supabase.rpc(name) : supabase.rpc(name, params: params);

Future<dynamic> _serverCreate(Map<String, dynamic> body) async =>
    (await supabase.functions.invoke('admin-create-operator', body: body)).data;

class AdminOperatorsPage extends StatefulWidget {
  const AdminOperatorsPage({super.key, this.zoneId, this.rpc, this.create});

  /// Ciudad elegida arriba. Quien no tiene ciudad entra a todas y sale siempre.
  final String? zoneId;

  /// Solo las pruebas los cambian.
  final OperatorRpc? rpc;
  final OperatorCreate? create;

  @override
  State<AdminOperatorsPage> createState() => _AdminOperatorsPageState();
}

class _AdminOperatorsPageState extends State<AdminOperatorsPage> {
  bool loading = true;
  bool busy = false;
  String? notice;
  bool noticeOk = false;
  List<Map<String, dynamic>> accesses = const [];
  List<OperatorPermission> catalog = const [];

  OperatorRpc get rpc => widget.rpc ?? _serverRpc;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
  }

  String _friendly(Object error) {
    final text = error.toString();
    if (text.contains('admin_panel_access_list') ||
        text.contains('Rol administrativo inválido')) {
      return 'Falta activar la función de operadores en la base. '
          'Avisa al administrador técnico.';
    }
    return friendlyError(error);
  }

  Future<void> _loadAll() async {
    setState(() => loading = true);
    try {
      final value = await rpc('admin_permission_catalog_v1', const {});
      if (!mounted) return;
      setState(() => catalog = parseOperatorPermissionCatalog(value));
    } catch (e) {
      if (!mounted) return;
      _say(_friendly(e));
    }
    try {
      final access = await rpc('admin_panel_access_list', const {});
      if (!mounted) return;
      setState(() => accesses = _rows(access));
    } catch (e) {
      if (!mounted) return;
      _say(_friendly(e));
    }
    if (!mounted) return;
    setState(() => loading = false);
  }

  void _say(String text, {bool ok = false}) => setState(() {
        notice = text;
        noticeOk = ok;
      });

  Future<void> _setAccess(String userId, String zone, bool active, List<String> modules) => rpc(
        'admin_set_panel_access_v2',
        {
          'p_user_id': userId,
          'p_access_role': 'operator',
          'p_zone_id': zone,
          'p_active': active,
          'p_environment': 'production',
          'p_allowed_modules': modules,
        },
      );

  /// Devuelve los módulos con los que quedó (el servidor los calcula de los permisos).
  Future<List<String>> _setPermissions(Map<String, dynamic> row, Set<String> permissions) async {
    final value = await rpc('admin_set_operator_permissions_v1',
        {'p_user_id': row['user_id'].toString(), 'p_permissions': permissions.toList()});
    return value is Map && value['modules'] is List ? _modulesOf({'allowed_modules': value['modules']}) : _modulesOf(row);
  }

  // Al apagar se guarda primero el acceso; al encender, primero los permisos:
  // así nadie entra con permisos viejos.
  Future<void> _save(Map<String, dynamic> row, OperatorEditResult result) async {
    final userId = row['user_id'].toString(), zone = (row['zone_id'] ?? '').toString();
    final permissions = result.permissions;
    var saved = '';
    setState(() => busy = true);
    try {
      var modules = _modulesOf(row);
      if (!result.active) {
        await _setAccess(userId, zone, false, modules);
        saved = 'El acceso quedó apagado, pero los permisos no se guardaron.';
        if (permissions != null) await _setPermissions(row, permissions);
      } else {
        if (permissions != null) {
          modules = await _setPermissions(row, permissions);
          saved = row['active'] == true
              ? 'Los permisos se guardaron, pero no se pudo confirmar el acceso.'
              : 'Los permisos se guardaron, pero el acceso sigue apagado.';
        }
        await _setAccess(userId, zone, true, modules);
      }
      if (!mounted) return;
      _say(result.active ? 'Permisos guardados. Los ve al instante.' : 'Acceso desactivado.', ok: true);
    } catch (e) {
      if (!mounted) return;
      _say('${saved.isEmpty ? 'No se guardó nada.' : saved} ${_friendly(e)}');
    }
    setState(() => busy = false);
    await _loadAll();
  }

  // «Permisos»: si puede entrar y qué puede hacer. La ciudad no cambia desde aquí.
  Future<void> _openEditor(Map<String, dynamic> row) async {
    final result = await showDialog<OperatorEditResult>(
      context: context,
      builder: (_) => OperatorEditDialog(
        title: _userName(row),
        subtitle: [(row['email'] ?? '').toString(), _zoneLabel(row)].where((v) => v.isNotEmpty).join(' · '),
        initialActive: row['active'] == true,
        catalog: catalog,
        initialPermissions: _permissionsOf(row, catalog),
      ),
    );
    if (result == null || !mounted) return;
    if (row['active'] == true && !result.active) {
      final ok = await adminConfirm(context,
          title: 'Desactivar operador',
          text: '${_userLabel(row)} dejará de entrar al panel.',
          action: 'Desactivar',
          danger: true);
      if (!ok || !mounted) return;
    }
    await _save(row, result);
  }

  Future<void> _addPerson() async {
    final added = await showDialog<_Added>(
        context: context,
        builder: (_) => _AddPersonDialog(accesses: accesses, rpc: rpc, create: widget.create ?? _serverCreate));
    if (added == null || !mounted) return;
    final (userId, warning, zone) = added;
    setState(() => notice = null);
    await _loadAll();
    if (!mounted) return;
    // Con un aviso no se abre nada encima: primero tiene que leerse.
    if (warning != null) return _say(warning);
    final row = accesses.where((r) => r['user_id']?.toString() == userId && r['access_role'] == 'operator');
    if (row.isEmpty) return;
    // A quien ya era operador no se le cambia nada hasta «Guardar»; ahí vale la ciudad elegida.
    await _openEditor({
      ...row.first,
      if (zone != null) ...{'zone_id': zone['id'], 'zone_name': zone['name'] ?? '', 'country': zone['country'] ?? ''},
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = operatorRows(catalog);
    final people = [
      for (final row in accesses)
        if (widget.zoneId == null || '${row['zone_id'] ?? ''}'.isEmpty || '${row['zone_id']}' == widget.zoneId) row,
    ];
    return AdminModulePage(
      summary: 'Quién entra al panel y qué puede hacer',
      onRefresh: _loadAll,
      actions: [
        FilledButton.icon(
          onPressed: busy ? null : _addPerson,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
          label: const Text('Agregar persona'),
        ),
      ],
      children: [
        if (notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SvNote(notice!, noticeOk ? svGreen : svAmber,
                noticeOk ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded),
          ),
        AdminCard(children: [
          if (loading && accesses.isEmpty)
            const PeopleSkeleton()
          else if (people.isEmpty)
            const PeopleEmpty('Solo entras tú.', icon: Icons.group_outlined),
          for (final (i, row) in people.indexed) _personRow(row, rows, i == people.length - 1),
        ]),
        const SvNote('Cada persona ve solo su ciudad. Lo que vale para todas las ciudades, da acceso o mueve claves de pago '
            'queda solo para ti.',
            adminUiMuted, Icons.lock_outline_rounded),
      ],
    );
  }

  Widget _personRow(Map<String, dynamic> row, List<OperatorRow> rows, bool last) {
    final operator = row['access_role'] == 'operator';
    final active = row['active'] == true;
    final selected = _permissionsOf(row, catalog);
    final count = rows.where((r) => operatorLevel(selected, r) != OperatorLevel.none).length;
    final open = busy || !operator ? null : () => _openEditor(row);
    final chips = <Widget>[
        if (!operator)
          SvChip(_roleLabel((row['access_role'] ?? '').toString()), svBlue)
        else if (!active || (catalog.isNotEmpty && count == 0))
          const SvChip('Sin acceso', adminUiMuted)
        else if (catalog.isNotEmpty)
          SvChip(count == 1 ? '1 módulo' : '$count módulos', svBlue),
        SvChip(active ? 'Activo' : 'Apagado', active ? svGreen : adminUiMuted),
    ];
    final buttons = <Widget>[
      if (operator)
        AdminSmallButtons(child: OutlinedButton.icon(
          onPressed: open,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Permisos'),
        )),
    ];
    Widget line({required bool wide, required bool last}) => AdminRow(
          leading: PersonAvatar(_userName(row)),
          title: _userName(row),
          subtitle: [_zoneLabel(row), (row['email'] ?? '').toString()].where((v) => v.isNotEmpty).join(' · '),
          last: last,
          onTap: open,
          chips: wide ? chips : const [],
          buttons: wide ? buttons : const [],
          // Sin flecha si el botón «Permisos» de abajo ya abre lo mismo.
          value: !wide && buttons.isNotEmpty ? const SizedBox.shrink() : null,
        );
    // En el teléfono las etiquetas y el botón empiezan en el borde de la tarjeta.
    return LayoutBuilder(builder: (_, box) {
      if (box.maxWidth >= 560) return line(wide: true, last: last);
      return Container(
        padding: const EdgeInsets.only(bottom: 11),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: adminUiLine))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          line(wide: false, last: true),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [...chips, ...buttons]),
        ]),
      );
    });
  }
}

/// A quién se agregó, un aviso si algo quedó a medias y, si ya era operador, la ciudad elegida.
typedef _Added = (String, String?, Map<String, dynamic>?);

/// «Agregar persona»: una cuenta que ya existe en la ciudad, o una nueva.
class _AddPersonDialog extends StatefulWidget {
  const _AddPersonDialog({required this.accesses, required this.rpc, required this.create});

  final List<Map<String, dynamic>> accesses;
  final OperatorRpc rpc;
  final OperatorCreate create;

  @override
  State<_AddPersonDialog> createState() => _AddPersonDialogState();
}

class _AddPersonDialogState extends State<_AddPersonDialog> {
  final search = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  List<Map<String, dynamic>> zones = const [];
  List<Map<String, dynamic>> results = const [];
  Map<String, dynamic>? user;
  String? zoneId;
  bool creating = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadZones());
  }

  @override
  void dispose() {
    search.dispose();
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  void _fail(String text) {
    if (!mounted) return;
    setState(() {
      busy = false;
      error = text;
    });
  }

  // Las ciudades de todos los países en una sola lista.
  Future<void> _loadZones() async {
    try {
      final all = <Map<String, dynamic>>[];
      for (final country in _rows(await widget.rpc('admin_country_list_scoped', const {}))) {
        final code = (country['country_code'] ?? '').toString().trim().toUpperCase();
        all.addAll(_rows(await widget.rpc('admin_zone_list_for_country', {'p_country_code': code})));
      }
      if (mounted) setState(() => zones = all);
    } catch (e) {
      _fail(friendlyError(e));
    }
  }

  /// Busca usuarios dentro de la ciudad elegida: el operador solo puede regir esa zona.
  Future<void> _search(String query) async {
    final text = query.trim(), zone = zoneId;
    if (zoneId == null || text.length < 3) {
      setState(() => results = const []);
      return;
    }
    try {
      final value = await widget.rpc(
        'admin_user_list_v4',
        {'p_channel': 'production', 'p_zone_id': zone, 'p_search': text, 'p_limit': 25, 'p_offset': 0},
      );
      // Si mientras tanto cambió la ciudad o la búsqueda, ya no sirve.
      if (mounted && zone == zoneId && search.text.trim() == text) setState(() => results = _rows(value));
    } catch (e) {
      if (zone == zoneId) _fail(friendlyError(e));
    }
  }

  Future<void> _assign() async {
    final chosen = user;
    final zone = zoneId;
    if (zone == null || chosen == null) return _fail('Elige la ciudad y la persona.');
    final userId = chosen['user_id'].toString();
    final current = widget.accesses.where((r) => r['user_id']?.toString() == userId);
    // No convertir cuentas de superadmin o monitor al asignar un operador.
    if (current.any((r) => r['access_role'] != 'operator')) {
      return _fail('Esta cuenta ya tiene otro rol en el panel. No se puede convertir en operador.');
    }
    final picked = zones.firstWhere((z) => z['id']?.toString() == zone, orElse: () => const {});
    // Ya es operador: se abre su ventana sin tocar el servidor, para no encenderlo con permisos viejos.
    if (current.isNotEmpty) return Navigator.pop<_Added>(context, (userId, null, picked));
    final city = _zoneLabel(picked);
    final ok = await adminConfirm(context,
        title: 'Dar acceso de operador',
        text: 'Vas a dar acceso a ${_userLabel(chosen)} en $city. Solo verá esa ciudad y lo que marques. ¿Continuar?',
        action: 'Confirmar');
    if (!ok || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.rpc('admin_set_panel_access_v2', {
        'p_user_id': userId,
        'p_access_role': 'operator',
        'p_zone_id': zone,
        'p_active': true,
        'p_environment': 'production',
        'p_allowed_modules': const <String>[],
      });
      await widget.rpc('admin_set_operator_permissions_v1', {'p_user_id': userId, 'p_permissions': const <String>[]});
      if (mounted) Navigator.pop<_Added>(context, (userId, null, null));
    } catch (e) {
      _fail(friendlyError(e));
    }
  }

  // Crea la cuenta con correo y contraseña en el servidor y le da acceso de operador.
  Future<void> _create() async {
    final mail = email.text.trim().toLowerCase();
    final zone = zoneId;
    if (zone == null) return _fail('Elige primero la ciudad.');
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(mail)) return _fail('Escribe un correo válido.');
    if (password.text.length < 8) return _fail('La contraseña inicial debe tener al menos 8 caracteres.');
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await widget.create({
        'email': mail,
        'password': password.text,
        'full_name': name.text.trim(),
        'zone_id': zone,
        'allowed_modules': const <String>[],
      });
      if (data is! Map || data['ok'] != true) {
        return _fail(data is Map && data['error'] != null ? data['error'].toString() : 'No se pudo crear la persona.');
      }
      final userId = data['user_id'].toString();
      // Entra sin nada marcado; los permisos se eligen a continuación.
      String? warning;
      try {
        await widget.rpc('admin_set_operator_permissions_v1', {'p_user_id': userId, 'p_permissions': const <String>[]});
      } catch (_) {
        warning = 'La cuenta se creó, pero quedó pudiendo ver Clientes. Ábrela y guarda sus permisos.';
      }
      if (mounted) Navigator.pop<_Added>(context, (userId, warning, null));
    } catch (e) {
      _fail(_friendlyCreate(e));
    }
  }

  String _friendlyCreate(Object error) {
    final text = error.toString();
    if (text.contains('404') ||
        text.contains('NOT_FOUND') ||
        text.contains('not found')) {
      return 'La función para crear operadores todavía no está publicada en Supabase.';
    }
    return friendlyError(error);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Agregar persona')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 6),
              AdminDropdownField<String?>(
                value: zoneId,
                decoration: const InputDecoration(labelText: 'Ciudad'),
                hint: const Text('Elige una ciudad'),
                items: [
                  for (final z in zones) DropdownMenuItem<String?>(value: z['id']?.toString(), child: Text(_zoneLabel(z))),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() {
                          zoneId = value;
                          user = null;
                          results = const [];
                          search.clear();
                        }),
              ),
              const SizedBox(height: 10),
              if (creating) ...[
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre completo (opcional)')),
                const SizedBox(height: 10),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Correo'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Contraseña inicial (mínimo 8 caracteres)'),
                ),
              ] else if (user == null) ...[
                TextField(
                  controller: search,
                  enabled: zoneId != null && !busy,
                  onChanged: _search,
                  decoration: const InputDecoration(labelText: 'Correo o nombre de su cuenta Express'),
                ),
                for (final row in results)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(_userLabel(row)),
                    subtitle: Text(const {'active': 'Cuenta activa', 'suspended': 'Suspendida', 'blocked': 'Bloqueada', 'pending': 'Por activar'}[row['account_status']] ?? ''),
                    onTap: () => setState(() {
                      user = row;
                      results = const [];
                    }),
                  ),
              ] else
                AdminRow(
                  leading: PersonAvatar(_userName(user!)),
                  title: _userName(user!),
                  subtitle: (user!['email'] ?? '').toString(),
                  buttons: [TextButton(onPressed: busy ? null : () => setState(() => user = null), child: const Text('Cambiar'))],
                  last: true,
                ),
              const SizedBox(height: 10),
              Text(
                creating
                    ? 'Se crea su cuenta Express. Después eliges qué puede hacer.'
                    : 'Debe tener una cuenta. Después eliges qué puede hacer.',
                style: const TextStyle(fontSize: 12.5, color: adminUiMuted),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                            creating = !creating;
                            error = null;
                          }),
                  child: Text(creating ? 'Ya tiene cuenta' : 'No tiene cuenta: crear una'),
                ),
              ),
              if (error != null) SvNote(error!, svRed, Icons.error_outline_rounded),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: busy || zoneId == null || (!creating && user == null) ? null : (creating ? _create : _assign),
          child: const Text('Agregar'),
        ),
      ],
    );
  }
}

/// Resultado de la ventana de permisos.
class OperatorEditResult {
  const OperatorEditResult({required this.active, this.permissions});

  final bool active;

  /// Permisos marcados (null si no se pudo leer el catálogo: no se tocan).
  final Set<String>? permissions;
}

/// Ventana de una persona: si puede entrar al panel y qué puede hacer.
class OperatorEditDialog extends StatefulWidget {
  const OperatorEditDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.initialActive,
    this.catalog = const [],
    this.initialPermissions = const {},
  });

  final String title;
  final String subtitle;
  final bool initialActive;
  final List<OperatorPermission> catalog;
  final Set<String> initialPermissions;

  @override
  State<OperatorEditDialog> createState() => _OperatorEditDialogState();
}

class _OperatorEditDialogState extends State<OperatorEditDialog> {
  late bool active = widget.initialActive;
  late Set<String> permissions = {...widget.initialPermissions};

  void _all(List<OperatorRow> rows, OperatorLevel level) => setState(() {
        for (final row in rows) {
          final top = level == OperatorLevel.all && row.viewOnly ? OperatorLevel.view : level;
          permissions = operatorSetLevel(permissions, widget.catalog, row, top);
        }
      });

  @override
  Widget build(BuildContext context) {
    final rows = operatorRows(widget.catalog);
    final narrow = adminNarrow(context);
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 28, vertical: 20),
      contentPadding: EdgeInsets.fromLTRB(narrow ? 14 : 24, 12, narrow ? 14 : 24, 8),
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title),
          Text(widget.subtitle, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: adminUiMuted)),
        ]),
      ),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminSwitchTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Puede entrar al panel'),
                subtitle: Text(active ? 'Sí' : 'No', style: const TextStyle(fontSize: 12, color: adminUiMuted)),
                value: active,
                onChanged: (value) => setState(() => active = value),
              ),
              // Quien está apagado muestra lo que tiene, para revisarlo antes de encenderlo.
              if ((active || !widget.initialActive) && widget.catalog.isEmpty)
                const SvNote('No se pudieron leer los permisos. Cierra y vuelve a intentar.', svAmber, Icons.cloud_off_rounded),
              if ((active || !widget.initialActive) && rows.isNotEmpty) ...[
                Row(children: [
                  const Expanded(child: Text('Qué puede hacer', style: TextStyle(fontWeight: FontWeight.w800, color: adminUiInk))),
                  TextButton(onPressed: () => _all(rows, OperatorLevel.all), child: const Text('Todo')),
                  TextButton(onPressed: () => _all(rows, OperatorLevel.none), child: const Text('Nada')),
                ]),
                for (final (i, row) in rows.indexed) ...[
                  OperatorRowTile(
                    key: ValueKey('operator-tile-${row.id}'),
                    row: row,
                    catalog: widget.catalog,
                    selected: permissions,
                    onChanged: (value) => setState(() => permissions = value),
                    last: i == rows.length - 1,
                  ),
                  if (row.id == 'drivers' && operatorLevel(permissions, row) == OperatorLevel.none)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(47, 4, 0, 6),
                      child: Text('Sin Conductores también se quitan En vivo y Alertas y SOS.',
                          style: TextStyle(fontSize: 12, color: svAmber)),
                    ),
                ],
                const SvNote(
                    'Solo en su ciudad. Quedan solo para ti: operadores y accesos (dan acceso); APK y versiones, ajustes generales, '
                    'interruptores, reglas de viajes, demanda, niveles, prioridad, redes generales y catálogo (valen para todas las ciudades); '
                    'claves y proveedores de pago, reembolsos y tarifas puestas a mano (dinero); crear ciudades y cobertura, zonas de riesgo '
                    '(no tienen ciudad); asesores, pruebas y registro de actividad.',
                    svBlue, Icons.verified_user_outlined),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context,
              OperatorEditResult(active: active, permissions: widget.catalog.isEmpty ? null : permissions)),
          icon: const Icon(Icons.save_outlined, size: 18),
          label: const Text('Guardar'),
        ),
      ],
    );
  }
}
