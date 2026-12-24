import 'dart:async';

import 'package:flutter/material.dart';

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

class AdminOperatorsPage extends StatefulWidget {
  const AdminOperatorsPage({super.key});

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
      final value = await supabase.rpc('admin_permission_catalog_v1');
      if (!mounted) return;
      setState(() => catalog = parseOperatorPermissionCatalog(value));
    } catch (e) {
      if (!mounted) return;
      _say(_friendly(e));
    }
    try {
      final access = await supabase.rpc('admin_panel_access_list');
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

  Future<void> _setAccess(String userId, String zone, bool active, List<String> modules) => supabase.rpc(
        'admin_set_panel_access_v2',
        params: {
          'p_user_id': userId,
          'p_access_role': 'operator',
          'p_zone_id': zone,
          'p_active': active,
          'p_environment': 'production',
          'p_allowed_modules': modules,
        },
      );

  Future<void> _setPermissions(String userId, Set<String> permissions) => supabase.rpc(
        'admin_set_operator_permissions_v1',
        params: {'p_user_id': userId, 'p_permissions': permissions.toList()},
      );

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
    setState(() => busy = true);
    try {
      final userId = row['user_id'].toString();
      await _setAccess(userId, (row['zone_id'] ?? '').toString(), result.active, _modulesOf(row));
      if (result.permissions != null) await _setPermissions(userId, result.permissions!);
      if (!mounted) return;
      _say(result.active ? 'Permisos guardados. Los ve al instante.' : 'Acceso desactivado.', ok: true);
    } catch (e) {
      if (!mounted) return;
      _say(_friendly(e));
    }
    setState(() => busy = false);
    await _loadAll();
  }

  Future<void> _addPerson() async {
    final userId = await showDialog<String>(context: context, builder: (_) => _AddPersonDialog(accesses: accesses));
    if (userId == null || !mounted) return;
    setState(() => notice = null);
    await _loadAll();
    if (!mounted) return;
    final row = accesses.where((r) => r['user_id']?.toString() == userId && r['access_role'] == 'operator');
    if (row.isNotEmpty) await _openEditor(row.first);
  }

  @override
  Widget build(BuildContext context) {
    final rows = operatorRows(catalog);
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
          else if (accesses.isEmpty)
            const PeopleEmpty('Solo entras tú.', icon: Icons.group_outlined),
          for (final (i, row) in accesses.indexed) _personRow(row, rows, i == accesses.length - 1),
        ]),
        const SvNote('Cada persona ve solo su ciudad. Reembolsos, credenciales y ajustes generales quedan solo para ti.',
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
    return AdminRow(
      leading: PersonAvatar(_userName(row)),
      title: _userName(row),
      subtitle: [_zoneLabel(row), (row['email'] ?? '').toString()].where((v) => v.isNotEmpty).join(' · '),
      last: last,
      onTap: open,
      chips: [
        if (!operator)
          SvChip(_roleLabel((row['access_role'] ?? '').toString()), svBlue)
        else if (!active || (catalog.isNotEmpty && count == 0))
          const SvChip('Sin acceso', adminUiMuted)
        else if (catalog.isNotEmpty)
          SvChip(count == 1 ? '1 módulo' : '$count módulos', svBlue),
        SvChip(active ? 'Activo' : 'Apagado', active ? svGreen : adminUiMuted),
      ],
      buttons: [
        if (operator)
          OutlinedButton.icon(
            onPressed: open,
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Permisos'),
          ),
      ],
    );
  }
}

/// «Agregar persona»: una cuenta que ya existe en la ciudad, o una nueva.
/// Devuelve el id de quien quedó como operador.
class _AddPersonDialog extends StatefulWidget {
  const _AddPersonDialog({required this.accesses});

  final List<Map<String, dynamic>> accesses;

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
      for (final country in _rows(await supabase.rpc('admin_country_list_scoped'))) {
        final code = (country['country_code'] ?? '').toString().trim().toUpperCase();
        all.addAll(_rows(await supabase.rpc('admin_zone_list_for_country', params: {'p_country_code': code})));
      }
      if (mounted) setState(() => zones = all);
    } catch (e) {
      _fail(friendlyError(e));
    }
  }

  /// Busca usuarios dentro de la ciudad elegida: el operador solo puede regir esa zona.
  Future<void> _search(String query) async {
    final text = query.trim();
    if (zoneId == null || text.length < 3) {
      setState(() => results = const []);
      return;
    }
    try {
      final value = await supabase.rpc(
        'admin_user_list_v4',
        params: {'p_channel': 'production', 'p_zone_id': zoneId, 'p_search': text, 'p_limit': 25, 'p_offset': 0},
      );
      if (mounted && search.text.trim() == text) setState(() => results = _rows(value));
    } catch (e) {
      _fail(friendlyError(e));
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
    final city = _zoneLabel(zones.firstWhere((z) => z['id']?.toString() == zone, orElse: () => const {}));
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
      // Si ya era operador, cambia de ciudad y conserva sus permisos.
      await supabase.rpc('admin_set_panel_access_v2', params: {
        'p_user_id': userId,
        'p_access_role': 'operator',
        'p_zone_id': zone,
        'p_active': true,
        'p_environment': 'production',
        'p_allowed_modules': current.isEmpty ? const <String>[] : _modulesOf(current.first),
      });
      if (current.isEmpty) {
        await supabase.rpc('admin_set_operator_permissions_v1', params: {'p_user_id': userId, 'p_permissions': const <String>[]});
      }
      if (mounted) Navigator.pop(context, userId);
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
      final response = await supabase.functions.invoke(
        'admin-create-operator',
        body: {
          'email': mail,
          'password': password.text,
          'full_name': name.text.trim(),
          'zone_id': zone,
          'allowed_modules': const <String>[],
        },
      );
      final data = response.data;
      if (data is! Map || data['ok'] != true) {
        return _fail(data is Map && data['error'] != null ? data['error'].toString() : 'No se pudo crear la persona.');
      }
      final userId = data['user_id'].toString();
      // Entra sin nada marcado; los permisos se eligen a continuación.
      try {
        await supabase.rpc('admin_set_operator_permissions_v1', params: {'p_user_id': userId, 'p_permissions': const <String>[]});
      } catch (_) {
        // La cuenta ya quedó creada: se sigue a sus permisos, donde se ve y se corrige.
      }
      if (mounted) Navigator.pop(context, userId);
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
      title: const Text('Agregar persona'),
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
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.title),
        Text(widget.subtitle, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: adminUiMuted)),
      ]),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Puede entrar al panel'),
                subtitle: Text(active ? 'Sí' : 'No', style: const TextStyle(fontSize: 12, color: adminUiMuted)),
                value: active,
                onChanged: (value) => setState(() => active = value),
              ),
              if (active && widget.catalog.isEmpty)
                const SvNote('No se pudieron leer los permisos. Cierra y vuelve a intentar.', svAmber, Icons.cloud_off_rounded),
              if (active && rows.isNotEmpty) ...[
                Row(children: [
                  const Expanded(child: Text('Qué puede hacer', style: TextStyle(fontWeight: FontWeight.w900, color: adminUiInk))),
                  TextButton(onPressed: () => _all(rows, OperatorLevel.all), child: const Text('Todo')),
                  TextButton(onPressed: () => _all(rows, OperatorLevel.none), child: const Text('Nada')),
                ]),
                for (final (i, row) in rows.indexed)
                  OperatorRowTile(
                    key: ValueKey('operator-tile-${row.id}'),
                    row: row,
                    catalog: widget.catalog,
                    selected: permissions,
                    onChanged: (value) => setState(() => permissions = value),
                    last: i == rows.length - 1,
                  ),
                const SvNote(
                    'Lo que ves aquí funciona de verdad. Restaurantes, Promociones, Servicios, Ciudades y Reportes todavía son solo tuyos, por eso no aparecen.',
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
