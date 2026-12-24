import 'package:flutter/material.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_dropdown_field.dart';

import 'core/supabase_client.dart';
import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'admin_module_ui.dart';
import 'core/admin_ui.dart';
import 'core/admin_controls.dart';

const Color _auditDark = Color(0xFF0F172A);

List<Map<String, dynamic>> _auditMaps(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
}

/// Grupos de cuentas de prueba. Va dentro de la pantalla que la contiene.
class AdminAuditSandboxPage extends StatefulWidget {
  const AdminAuditSandboxPage({super.key, this.canEdit = false, this.rpc});

  final bool canEdit;
  final AdminSettingsRpc? rpc;

  @override
  State<AdminAuditSandboxPage> createState() => _AdminAuditSandboxPageState();
}

class _AdminAuditSandboxPageState extends State<AdminAuditSandboxPage> {
  late Future<Map<String, dynamic>> state = _load();
  bool saving = false;

  Future<Map<String, dynamic>> _load() async {
    final value = widget.rpc != null
        ? await widget.rpc!('admin_audit_sandbox_state', null)
        : await supabase.rpc('admin_audit_sandbox_state');
    if (value is! Map) throw StateError('Respuesta vacía del servidor');
    return Map<String, dynamic>.from(value);
  }

  void _refresh() => setState(() {
        state = _load();
      });

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(0xFFB42318) : _auditDark,
      ),
    );
  }

  Future<void> _createGroup() async {
    final nameController = TextEditingController();
    final slugController = TextEditingController();

    final create = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Nuevo grupo de cuentas de prueba')),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  hintText: 'Auditoría Cuba',
                ),
                onChanged: (value) {
                  if (slugController.text.isNotEmpty) return;
                  final slug = value
                      .trim()
                      .toLowerCase()
                      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                      .replaceAll(RegExp(r'^-+|-+$'), '');
                  slugController.text = slug;
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: slugController,
                decoration: const InputDecoration(
                  labelText: 'Identificador',
                  hintText: 'auditoria-cuba',
                  helperText: 'Solo letras minúsculas, números, guion y guion bajo.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Crear'),
          ),
        ],
      ),
    );

    if (create != true) {
      nameController.dispose();
      slugController.dispose();
      return;
    }

    try {
      setState(() => saving = true);
      await supabase.rpc(
        'admin_upsert_audit_group',
        params: {
          'p_group_id': null,
          'p_name': nameController.text.trim(),
          'p_slug': slugController.text.trim(),
          'p_active': true,
        },
      );
      _snack('Grupo de prueba creado.');
      _refresh();
    } catch (error) {
      _snack('No se pudo crear el grupo: ${friendlyError(error)}', error: true);
    } finally {
      nameController.dispose();
      slugController.dispose();
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _toggleGroup(Map<String, dynamic> group, bool active) async {
    try {
      await supabase.rpc(
        'admin_set_audit_group_active',
        params: {
          'p_group_id': group['id'],
          'p_active': active,
        },
      );
      _snack(active
          ? 'Entorno activado. El aislamiento está operativo.'
          : 'Entorno pausado. Sus miembros siguen aislados y no reciben tráfico de producción.');
      _refresh();
    } catch (error) {
      _snack('No se pudo actualizar el entorno: ${friendlyError(error)}', error: true);
    }
  }

  Future<void> _addMember(
    Map<String, dynamic> group,
    List<Map<String, dynamic>> candidates,
    String role,
  ) async {
    final roleLabel = role == 'driver' ? 'conductor' : 'pasajero';
    final eligible = candidates.where((candidate) {
      final id = candidate['id']?.toString();
      if (id == null || id.isEmpty) return false;
      final currentGroup = candidate['group_id']?.toString();
      return currentGroup == null ||
          currentGroup.isEmpty ||
          currentGroup == group['id']?.toString();
    }).toList();

    if (eligible.isEmpty) {
      _snack('No hay usuarios disponibles para asignar.', error: true);
      return;
    }

    String? selectedId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text('Añadir $roleLabel')),
          content: SizedBox(
            width: 520,
            child: AdminDropdownField<String>(
              isExpanded: true,
              initialValue: selectedId,
              decoration: InputDecoration(
                labelText: 'Cuenta de $roleLabel',
                helperText:
                    'Esta cuenta quedará aislada junto con los demás miembros del grupo.',
              ),
              items: eligible.map((candidate) {
                final name =
                    candidate['full_name']?.toString().trim() ?? '';
                final email = candidate['email']?.toString() ?? '';
                final label = name.isEmpty ? email : '$name · $email';
                return DropdownMenuItem<String>(
                  value: candidate['id'].toString(),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (value) => setLocal(() => selectedId = value),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: selectedId == null
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Asignar'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || selectedId == null) return;

    try {
      await supabase.rpc(
        'admin_set_audit_group_member',
        params: {
          'p_group_id': group['id'],
          'p_user_id': selectedId,
          'p_role': role,
          'p_enabled': true,
        },
      );
      _snack('Cuenta añadida al entorno de prueba.');
      _refresh();
    } catch (error) {
      _snack('No se pudo asignar la cuenta: ${friendlyError(error)}', error: true);
    }
  }

  Future<void> _removeMember(Map<String, dynamic> member) async {
    final label = (member['full_name']?.toString().trim().isNotEmpty ?? false)
        ? member['full_name'].toString()
        : (member['email'] ?? 'esta cuenta').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Quitar del entorno')),
        content: Text(
          '¿Quitar a $label del entorno de prueba? Volverá a la operación normal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await supabase.rpc(
        'admin_remove_audit_group_member',
        params: {'p_user_id': member['user_id']},
      );
      _snack('Cuenta retirada del entorno.');
      _refresh();
    } catch (error) {
      _snack('No se pudo retirar la cuenta: ${friendlyError(error)}', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: state,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(20), child: LinearProgressIndicator());
          }
          if (snapshot.hasError) {
            return AdminCard(
              title: 'No se pudieron cargar las cuentas de prueba',
              trailing: TextButton(onPressed: _refresh, child: const Text('Reintentar')),
              children: [Text(friendlyError(snapshot.error), style: const TextStyle(color: adminUiMuted))],
            );
          }
          final groups = _auditMaps(snapshot.data?['groups']);
          final candidates = _auditMaps(snapshot.data?['candidates']);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFFE8F8EE), borderRadius: BorderRadius.circular(12)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.verified_user_rounded, size: 18, color: Color(0xFF067647)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Aislamiento activo: viajes, ofertas, avisos y delivery solo se cruzan entre cuentas de prueba '
                    'del mismo entorno. Las cuentas sin entorno continúan operando normalmente en producción.',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF067647)),
                  ),
                ),
              ]),
            ),
            AdminCard(
              title: 'Cuentas de prueba',
              subtitle: 'Sus viajes, ofertas, avisos y pedidos solo se cruzan entre cuentas de prueba del mismo grupo. '
                  'Las demás siguen en producción.',
              trailing: widget.canEdit
                  ? OutlinedButton.icon(
                      onPressed: saving ? null : _createGroup,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Nuevo grupo'),
                    )
                  : null,
              children: [
                if (groups.isEmpty)
                  const Text('No hay grupos. Crea uno y asigna al menos un pasajero y un conductor.',
                      style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
              ],
            ),
            for (final group in groups) _groupCard(group, candidates),
          ]);
        },
      );

  Widget _groupCard(Map<String, dynamic> group, List<Map<String, dynamic>> candidates) {
    final active = group['active'] == true;
    final members = _auditMaps(group['members']);
    Widget role(String key, IconData icon, String title, String empty, String add) {
      final list = members.where((m) => m['role'] == key).toList();
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: adminUiLine), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 17, color: adminUiBlue),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
          ]),
          const SizedBox(height: 4),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(empty, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
            ),
          for (final m in list) _member(m),
          if (widget.canEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: AdminSmallButtons(
                child: OutlinedButton.icon(
                  onPressed: () => _addMember(group, candidates, key),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: Text(add),
                ),
              ),
            ),
        ]),
      );
    }

    final passengers = role('passenger', Icons.person_outline_rounded, 'Pasajeros de prueba',
        'Sin pasajero asignado', 'Añadir pasajero');
    final drivers = role('driver', Icons.directions_car_filled_outlined, 'Conductores de prueba',
        'Sin conductor asignado', 'Añadir conductor');
    return AdminCard(children: [
      Row(children: [
        const AdminIconTile(icon: Icons.science_rounded, color: adminUiBlue, background: Color(0xFFEAF1FF), size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((group['name'] ?? 'Entorno de prueba').toString(),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk)),
            Text(active ? 'Aislado · activo' : 'Pausado · aislado',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: adminUiMuted)),
          ]),
        ),
        AdminSwitch(value: active, onChanged: widget.canEdit ? (v) => _toggleGroup(group, v) : null),
      ]),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (_, box) => box.maxWidth < 560
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                passengers,
                const SizedBox(height: 10),
                drivers,
              ])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: passengers),
                const SizedBox(width: 10),
                Expanded(child: drivers),
              ]),
      ),
    ]);
  }

  Widget _member(Map<String, dynamic> member) {
    final name = member['full_name']?.toString().trim() ?? '';
    final email = member['email']?.toString() ?? '';
    return AdminRow(
      icon: Icons.person_rounded,
      color: member['enabled'] != false ? adminUiBlue : adminUiMuted,
      title: name.isEmpty ? email : name,
      subtitle: name.isEmpty ? '' : email,
      value: widget.canEdit
          ? IconButton(
              tooltip: 'Quitar del entorno',
              onPressed: () => _removeMember(member),
              icon: const Icon(Icons.close_rounded, size: 18),
            )
          : null,
    );
  }
}
