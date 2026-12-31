import 'package:flutter/material.dart';

import 'admin_services_dialogs.dart' show SvChip;
import 'admin_services_model.dart';
import 'core/admin_ui.dart';

/// Permiso fino de un operador de zona (por ejemplo «Aprobar conductores»).
/// El catálogo viene del servidor (`admin_permission_catalog_v1`) para que el
/// panel y las reglas del servidor siempre coincidan.
class OperatorPermission {
  const OperatorPermission({
    required this.key,
    required this.moduleKey,
    required this.group,
    required this.label,
    this.sensitive = false,
    this.ready = true,
  });

  final String key;
  final String moduleKey;
  final String group;
  final String label;
  final bool sensitive;

  /// El servidor ya deja actuar a un operador en este módulo. Si es falso, el
  /// permiso se guarda pero no tiene efecto hasta que la zona lo habilite.
  final bool ready;
}

List<OperatorPermission> parseOperatorPermissionCatalog(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map(
        (row) => OperatorPermission(
          key: row['key'].toString(),
          moduleKey: row['module_key'].toString(),
          group: row['group_label'].toString(),
          label: row['label'].toString(),
          sensitive: row['sensitive'] == true,
          ready: row['ready'] != false,
        ),
      )
      .toList();
}

String _moduleOf(String key) => key.split('.').first;

/// Un permiso sin el «Ver» de su módulo no tiene sentido: marcarlo completa el
/// «Ver». Quitar el «Ver» quita todo el módulo. Operación en vivo y SOS piden
/// Dashboard y Conductores (igual que en el servidor).
Set<String> operatorPermissionsToggled(
  Iterable<String> current,
  String key,
  bool enabled,
) {
  var result = {...current};
  final module = _moduleOf(key);
  final viewKey = '$module.view';
  if (enabled) {
    result
      ..add(key)
      ..add(viewKey);
    // Los aliados se abren desde «Ciudades».
    if (module == 'partners') result.add('zones.view');
    // La prioridad lista nombres; lo que se asigna a mano se abre desde «Viajes».
    if (module == 'driver_priority') result.add('drivers.view');
    if (key == 'manual_dispatch.create') result.add('trips.view');
    // Sin «cambiar tarifas» no sirve.
    if (key == 'fares.money') result.add('fares.edit');
    if (module == 'live_operations' || module == 'safety_sos') {
      result.addAll(const ['dashboard.view', 'drivers.view']);
    }
  } else {
    result.remove(key);
    if (key == viewKey) {
      result.removeWhere((k) => _moduleOf(k) == module);
    }
    if (key == 'fares.edit') result.remove('fares.money');
    if (key == 'drivers.view') result.removeWhere((k) => _moduleOf(k) == 'driver_priority');
    if (key == 'trips.view') result.remove('manual_dispatch.create');
    if (key == 'zones.view') {
      result.removeWhere((k) => _moduleOf(k) == 'partners');
    }
    if (key == 'dashboard.view' || key == 'drivers.view') {
      result = _withoutDependents(result);
    }
  }
  return result;
}

/// En vivo y SOS no quedan sin Inicio y Conductores.
Set<String> _withoutDependents(Set<String> current) => current
    .where((k) => !const {'live_operations', 'safety_sos'}.contains(_moduleOf(k)))
    .toSet();

/// Marca o desmarca todos los permisos de un módulo.
Set<String> operatorPermissionsSetModule(
  Iterable<String> current,
  List<OperatorPermission> catalog,
  String moduleKey,
  bool enabled,
) {
  var result = {...current};
  final keys = catalog.where((p) => p.moduleKey == moduleKey).map((p) => p.key);
  if (enabled) {
    for (final key in keys) {
      result = operatorPermissionsToggled(result, key, true);
    }
  } else {
    result.removeAll(keys);
    if (moduleKey == 'dashboard' || moduleKey == 'drivers') {
      result = _withoutDependents(result);
    }
  }
  return result;
}

/// «Ver» de cada módulo con permisos finos que ya tiene asignado (para cuentas
/// nuevas o antiguas que solo tenían la lista de módulos).
Set<String> operatorViewPermissionsFor(
  Iterable<String> modules,
  List<OperatorPermission> catalog,
) {
  final have = modules.toSet();
  return catalog
      .where((p) => p.key == '${p.moduleKey}.view' && have.contains(p.moduleKey))
      .map((p) => p.key)
      .toSet();
}

/// Módulos que el servidor ya deja usar a un operador (`runtime_ready`). Cada uno debe tener
/// su fila: la prueba lo comprueba. Al abrir otro módulo se añade aquí.
const Set<String> operatorReadyModules = {
  'dashboard',
  'live_operations',
  'trips',
  'delivery',
  'drivers',
  'users',
  'safety_sos',
  'payments',
  'fares',
  'subscriptions',
  'notifications',
  'marketplace',
  'benefits',
  'passenger_ads',
  'services',
  'zones',
  'partners',
  'reports',
  'dynamic_pricing',
  'manual_dispatch',
  'integrity',
  'tutorials',
  'driver_priority',
};

/// Solo del administrador central: aunque el catálogo los trajera, no se ofrecen.
const Set<String> operatorCentralOnlyModules = {
  'operators',
  'builds',
  'settings',
  'advanced_settings',
  'audit',
  'test_environments',
  'qa_load',
};

/// Fila de «Qué puede hacer». Junta los módulos del servidor que se dan a la vez.
class OperatorRow {
  const OperatorRow(this.id, this.name, this.description, this.icon, this.permissions, {this.viewOnly = false});

  final String id;
  final String name;
  final String description;
  final IconData icon;
  final List<OperatorPermission> permissions;

  /// Solo «Nada» o «Ver».
  final bool viewOnly;

  Set<String> get modules => permissions.map((p) => p.moduleKey).toSet();
  Set<String> get keys => permissions.map((p) => p.key).toSet();
}

// id de la fila: (módulos, nombre, texto, ícono). Lo que no esté aquí usa el nombre del catálogo.
const Map<String, (Set<String>, String, String, IconData)> _rowTexts = {
  'home': ({'dashboard', 'live_operations'}, 'Inicio y En vivo', 'Ver el mapa y las cifras; redes sociales de su ciudad', Icons.map_rounded),
  'trips': ({'trips'}, 'Pedidos y viajes', 'Asignar, reasignar, liberar, cancelar', Icons.receipt_long_rounded),
  'drivers': ({'drivers'}, 'Conductores y solicitudes', 'Aprobar, suspender, documentos y servicios', Icons.drive_eta_rounded),
  'users': ({'users'}, 'Clientes', 'Editar, suspender y bloquear', Icons.people_rounded),
  'safety_sos': ({'safety_sos'}, 'Alertas y SOS', 'Resolver emergencias', Icons.shield_rounded),
  'payments': ({'payments'}, 'Dinero', 'Ver pagos y ajustar saldos', Icons.account_balance_wallet_rounded),
  'services': ({'services'}, 'Servicios', 'Encender y apagar los servicios de su ciudad', Icons.local_taxi_rounded),
  'fares': ({'fares'}, 'Precios', 'Tarifas, adicionales y cobros de su ciudad', Icons.sell_outlined),
  'zones': ({'zones', 'partners'}, 'Ciudades y aliados', 'Servicios, portada, barra, aliados y sus cortes en su ciudad', Icons.location_city_rounded),
  'marketplace': ({'marketplace'}, 'Restaurantes y Súper', 'Locales, portada, pedidos y cortes de su ciudad', Icons.storefront_rounded),
  'benefits': ({'benefits'}, 'Cupones y premios', 'Cupones, regalos, retos, campeonato y niveles de su ciudad', Icons.card_giftcard_rounded),
  'passenger_ads': ({'passenger_ads'}, 'Banners e inicio de la app', 'Los anuncios y las secciones que ve el pasajero de su ciudad', Icons.view_carousel_outlined),
  'subscriptions': ({'subscriptions'}, 'Suscripciones', 'Crear planes', Icons.workspace_premium_outlined),
  'notifications': ({'notifications'}, 'Avisos y soporte', 'Enviar avisos y responder a las personas', Icons.notifications_active_rounded),
  'manual_dispatch': ({'manual_dispatch'}, 'Despacho manual', 'Ver el despacho y asignar un conductor a mano', Icons.hail_rounded),
  'integrity': ({'integrity'}, 'Viajes sospechosos', 'Revisar viajes marcados y sancionar en su ciudad', Icons.policy_outlined),
  'driver_priority': ({'driver_priority'}, 'Prioridad de conductores', 'Ver la prioridad por reputación de su ciudad', Icons.low_priority_rounded),
  'dynamic_pricing': ({'dynamic_pricing'}, 'Demanda', 'Ver el precio por demanda; los ajustes son del principal', Icons.trending_up_rounded),
  'reports': ({'reports'}, 'Reportes', 'Los resultados de su ciudad y exportarlos', Icons.bar_chart_rounded),
  'tutorials': ({'tutorials'}, 'Tutoriales', 'Los videos para conductores de su ciudad', Icons.play_circle_outline_rounded),
};

/// Filas sin «Todo». En estas, además, el permiso de cambiar no existe para el operador.
const _viewOnlyModules = {'driver_priority', 'dynamic_pricing'};

/// Las filas salen del catálogo del servidor: solo lo que ya funciona (`ready`).
List<OperatorRow> operatorRows(List<OperatorPermission> catalog) {
  final usable = catalog
      .where((p) => p.ready && !operatorCentralOnlyModules.contains(p.moduleKey)
          && (!_viewOnlyModules.contains(p.moduleKey) || _isView(p.key)))
      .toList();
  final rows = <OperatorRow>[];
  for (final entry in _rowTexts.entries) {
    final (modules, name, description, icon) = entry.value;
    final permissions = usable.where((p) => modules.contains(p.moduleKey)).toList();
    if (permissions.isEmpty) continue;
    rows.add(OperatorRow(entry.key, name, description, icon, permissions,
        viewOnly: entry.key == 'home' || _viewOnlyModules.contains(entry.key)));
  }
  final known = _rowTexts.values.expand((t) => t.$1).toSet();
  for (final module in usable.map((p) => p.moduleKey).toSet()) {
    if (known.contains(module)) continue;
    final permissions = usable.where((p) => p.moduleKey == module).toList();
    rows.add(OperatorRow(module, permissions.first.group, permissions.map((p) => p.label).join(', '),
        Icons.widgets_outlined, permissions));
  }
  return rows;
}

enum OperatorLevel { none, view, all, custom }

bool _isView(String key) => key == '${_moduleOf(key)}.view';

/// Nada: sin «Ver». Ver: solo los «Ver». Todo: todos los permisos de la fila.
OperatorLevel operatorLevel(Iterable<String> selected, OperatorRow row) {
  final on = row.keys.intersection(selected.toSet());
  if (!on.any(_isView)) return OperatorLevel.none;
  final views = row.keys.where(_isView).toSet();
  if (!row.viewOnly && row.keys.length > views.length && on.length == row.keys.length) return OperatorLevel.all;
  return on.length == views.length && on.containsAll(views) ? OperatorLevel.view : OperatorLevel.custom;
}

/// Pone la fila en «Nada», «Ver» o «Todo», con las dependencias del servidor.
Set<String> operatorSetLevel(Iterable<String> current, List<OperatorPermission> catalog, OperatorRow row, OperatorLevel level) {
  var result = {...current};
  for (final module in row.modules) {
    result = operatorPermissionsSetModule(result, catalog, module, false);
  }
  if (level == OperatorLevel.view) {
    for (final key in row.keys.where(_isView)) {
      result = operatorPermissionsToggled(result, key, true);
    }
  } else if (level == OperatorLevel.all) {
    for (final module in row.modules) {
      result = operatorPermissionsSetModule(result, catalog, module, true);
    }
  }
  return result;
}

/// Una fila con sus botones «Nada / Ver / Todo» y, plegados, los permisos uno a uno.
class OperatorRowTile extends StatefulWidget {
  const OperatorRowTile({super.key, required this.row, required this.catalog, required this.selected, required this.onChanged, this.last = false});

  final OperatorRow row;
  final List<OperatorPermission> catalog;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool last;

  @override
  State<OperatorRowTile> createState() => _OperatorRowTileState();
}

class _OperatorRowTileState extends State<OperatorRowTile> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final level = operatorLevel(widget.selected, row);
    final levels = [
      (OperatorLevel.none, 'Nada'),
      (OperatorLevel.view, 'Ver'),
      if (!row.viewOnly && row.keys.any((k) => !_isView(k))) (OperatorLevel.all, 'Todo'),
    ];
    final choice = Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (level == OperatorLevel.custom) const SvChip('A medida', svAmber),
      SegmentedButton<OperatorLevel>(
        key: ValueKey('operator-level-${row.id}'),
        segments: [for (final (value, label) in levels) ButtonSegment(value: value, label: Text(label))],
        selected: {if (level != OperatorLevel.custom) level},
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        onSelectionChanged: (v) => widget.onChanged(
            operatorSetLevel(widget.selected, widget.catalog, row, v.isEmpty ? level : v.first)),
      ),
    ]);
    final text = InkWell(
      key: ValueKey('operator-row-${row.id}'),
      onTap: () => setState(() => open = !open),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          AdminIconTile(icon: row.icon, color: svBlue, background: svBlue.withValues(alpha: .1), size: 36),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
              Text(row.description, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
            ]),
          ),
          Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20, color: adminUiMuted),
        ]),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(border: widget.last ? null : const Border(bottom: BorderSide(color: Color(0xFFEDF1F6)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(
          builder: (_, box) => box.maxWidth < 520
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  text,
                  Padding(padding: const EdgeInsets.only(left: 47, top: 4), child: choice),
                ])
              : Row(children: [Expanded(child: text), const SizedBox(width: 10), choice]),
        ),
        if (open)
          for (final p in row.permissions)
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: CheckboxListTile(
                key: ValueKey('operator-permission-${p.key}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: widget.selected.contains(p.key),
                title: Text(p.key == 'dashboard.view' ? 'Ver Inicio' : p.label),
                subtitle: p.sensitive ? const Text('Dato sensible', style: TextStyle(fontSize: 11, color: svAmber)) : null,
                onChanged: (v) => widget.onChanged(operatorPermissionsToggled(widget.selected, p.key, v == true)),
              ),
            ),
      ]),
    );
  }
}
