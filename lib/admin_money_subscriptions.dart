import 'dart:async';

import 'package:flutter/material.dart';
import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart';
import 'admin_people_board.dart';
import 'admin_person_money.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_dropdown_field.dart';

import 'admin_control_sections.dart';
import 'core/supabase_client.dart';

class AdminDriverSubscriptionsPage extends StatefulWidget {
  final String channel;
  final bool canEdit;
  final String? countryCode;
  final String? zoneId;

  const AdminDriverSubscriptionsPage({
    super.key,
    this.channel = 'production',
    this.canEdit = true,
    this.countryCode,
    this.zoneId,
  });

  @override
  State<AdminDriverSubscriptionsPage> createState() =>
      _AdminDriverSubscriptionsPageState();
}

class _AdminDriverSubscriptionsPageState
    extends State<AdminDriverSubscriptionsPage> {
  bool loading = true;
  bool savingSettings = false;
  final TextEditingController trialDays = TextEditingController(text: '0');
  String? error;
  List<Map<String, dynamic>> plans = const [];
  List<Map<String, dynamic>> drivers = const [];
  Map<String, Map<String, dynamic>> gifts = {};
  String giftFilter = 'all';
  List<Map<String, dynamic>> zones = const [];
  String? selectedZoneKey;
  Map<String, dynamic> settings = const {};
  Map<String, dynamic> provider = const {};
  // Grupo que se administra: 'general' o el id del sindicato.
  String selectedGroup = 'general';
  Map<String, dynamic> zoneSettings = const {};
  Map<String, dynamic> generalGroup = const {};
  List<Map<String, dynamic>> partnerGroups = const [];
  Timer? clock;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> _maps(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Map<String, dynamic>? _selectedPartner() {
    if (selectedGroup == 'general') return null;
    for (final partner in partnerGroups) {
      if (partner['partner_id']?.toString() == selectedGroup) return partner;
    }
    return null;
  }

  // Ajusta planes e interruptores visibles al grupo seleccionado.
  void _applyGroupView() {
    final partner = _selectedPartner();
    if (partner == null && selectedGroup != 'general') {
      selectedGroup = 'general';
    }
    final group = partner ?? generalGroup;
    plans = _maps(group['plans']);
    settings = {
      ...zoneSettings,
      'enabled': group['enabled'] ?? false,
      'enforce_access': group['enforce_access'] ?? false,
    };
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = plans.isEmpty && settings.isEmpty;
        error = null;
      });
    }

    String? loadError;
    List<Map<String, dynamic>> zoneRows = zones;
    String? zoneKey = selectedZoneKey;

    try {
      final rawZones = await supabase.rpc(
        'admin_zone_list_for_country',
        params: {'p_country_code': widget.countryCode},
      );
      zoneRows = _maps(rawZones)
          .where((row) => row['id']?.toString() == widget.zoneId)
          .toList();
      zoneKey = zoneRows.isEmpty
          ? null
          : zoneRows.first['zone_key']?.toString();
      if (mounted) {
        setState(() {
          zones = zoneRows;
          selectedZoneKey = zoneKey;
        });
      }
    } catch (e) {
      loadError = 'Zonas: ' + friendlyError(e);
    }

    if (zoneKey != null && zoneKey.isNotEmpty) {
      try {
        final groupsRaw = await supabase.rpc(
          'admin_subscription_groups_v1',
          params: {'p_zone_key': zoneKey},
        );
        if (mounted && groupsRaw is Map) {
          final data = Map<String, dynamic>.from(groupsRaw);
          setState(() {
            generalGroup = Map<String, dynamic>.from(
              data['general'] as Map? ?? const {},
            );
            partnerGroups = _maps(data['partners']);
            _applyGroupView();
          });
        }
      } catch (e) {
        loadError ??= 'Planes: ' + friendlyError(e);
      }

      try {
        final settingsRow = await supabase.rpc(
          'admin_zone_subscription_settings',
          params: {'p_zone_key': zoneKey},
        );
        if (mounted && settingsRow is Map) {
          setState(() {
            zoneSettings = Map<String, dynamic>.from(settingsRow);
            _applyGroupView();
          });
        }
      } catch (e) {
        loadError ??= 'Configuración: ' + friendlyError(e);
      }

      try {
        final trial = await supabase.rpc(
          'admin_driver_trial_days_get_v1',
          params: {'p_zone_key': zoneKey},
        );
        if (mounted) trialDays.text = trialSaved = (trial ?? 0).toString();
      } catch (_) {}

      try {
        final giftRows = await supabase.rpc(
          'admin_driver_welcome_gifts_v1',
          params: {'p_zone_key': zoneKey},
        );
        if (mounted) {
          setState(() => gifts = {
                for (final g in _maps(giftRows)) g['driver_id'].toString(): g,
              });
        }
      } catch (_) {}

      try {
        final driverRows = await supabase.rpc(
          'admin_driver_subscriptions_channel_v1',
          params: {
            'p_search': '',
            'p_zone_key': zoneKey,
            'p_channel': widget.channel,
          },
        );
        if (mounted) {
          setState(() => drivers = _maps(driverRows));
        }
      } catch (e) {
        loadError ??= 'Conductores: ' + friendlyError(e);
      }

    } else {
      if (mounted) {
        setState(() {
          plans = const [];
          drivers = const [];
          settings = const {};
        });
      }
    }

    try {
      final response = await supabase.functions.invoke(
        'driver-subscription-admin',
        body: const {'action': 'get'},
      );
      if (response.data is Map && mounted) {
        setState(() {
          provider = Map<String, dynamic>.from(response.data as Map);
        });
      }
    } catch (e) {
      loadError ??= 'VeriPagos: ' + friendlyError(e);
    }

    if (!mounted) return;
    setState(() {
      loading = false;
      error = loadError;
    });
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  String _money(Object? raw, [String? currency]) {
    final value = raw is num ? raw : num.tryParse(raw?.toString() ?? '') ?? 0;
    return adminMoney(value, currency ?? settings['currency_code']?.toString() ?? 'BOB');
  }

  /// Días que le quedan al plan, como en la maqueta.
  String _remaining(Object? raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '');
    if (value == null) return 'Sin plan';
    final left = value.toUtc().difference(DateTime.now().toUtc());
    if (left.isNegative) return 'Vencido';
    if (left.inHours < 24) return 'vence hoy';
    final days = (left.inSeconds / 86400).ceil();
    return days == 1 ? '1 día' : '$days días';
  }

  List<String> _benefits(Map<String, dynamic> plan) {
    final raw = plan['benefits'];
    if (raw is! List) return const [];
    return raw.map((e) => e.toString()).toList();
  }

  Future<void> _editPlan([Map<String, dynamic>? plan]) async {
    final zoneKey = selectedZoneKey;
    if (zoneKey == null) {
      _snack('Selecciona una zona.');
      return;
    }

    final code = TextEditingController(text: plan?['code']?.toString() ?? '');
    final name = TextEditingController(text: plan?['name']?.toString() ?? '');
    final amount =
        TextEditingController(text: plan?['amount']?.toString() ?? '');
    final days = TextEditingController(text: plan?['days']?.toString() ?? '');
    final benefits =
        TextEditingController(text: plan == null ? '' : _benefits(plan).join('\n'));
    var active = plan?['active'] != false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(plan == null ? 'Nuevo plan' : 'Editar plan')),
          content: SizedBox(
            width: 512,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdminFields([
                  TextField(
                    controller: code,
                    enabled: plan == null,
                    decoration: const InputDecoration(
                      labelText: 'Código',
                      helperText: 'Ej. daily, weekly, monthly',
                    ),
                  ),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                  ),
                  TextField(
                    controller: amount,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText:
                          'Precio (' + (settings['currency_code'] ?? 'BOB').toString() + ')',
                    ),
                  ),
                  TextField(
                    controller: days,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Días de acceso',
                    ),
                  ),
                  AdminWide(TextField(
                    controller: benefits,
                    minLines: 3,
                    maxLines: 8,
                    decoration: const InputDecoration(labelText: 'Beneficios', helperText: 'Un beneficio por línea'),
                  )),
                  ]),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Plan visible y activo'),
                    value: active,
                    onChanged: (v) => setLocal(() => active = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) {
      code.dispose();
      name.dispose();
      amount.dispose();
      days.dispose();
      benefits.dispose();
      return;
    }

    final parsedAmount =
        parseAdminMoney(amount.text, settings['currency_code']?.toString())?.toDouble();
    final parsedDays = int.tryParse(days.text.trim());
    final benefitList = benefits.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (code.text.trim().isEmpty ||
        name.text.trim().isEmpty ||
        parsedAmount == null ||
        parsedAmount < 0 ||
        parsedDays == null ||
        parsedDays < 1) {
      _snack('Revisa código, nombre, precio y duración.');
      return;
    }

    final partner = _selectedPartner();
    try {
      if (partner == null) {
        await supabase.rpc(
          'admin_upsert_driver_subscription_plan',
          params: {
            'p_id': plan?['id'],
            'p_zone_key': zoneKey,
            'p_code': code.text.trim(),
            'p_name': name.text.trim(),
            'p_amount': parsedAmount,
            'p_days': parsedDays,
            'p_benefits': benefitList,
            'p_active': active,
            'p_sort_order': plan?['sort_order'] ?? (plans.length + 1) * 10,
          },
        );
      } else {
        await supabase.rpc(
          'admin_subscription_partner_plan_upsert_v1',
          params: {
            'p_id': plan?['id'],
            'p_partner_id': partner['partner_id'],
            'p_code': code.text.trim(),
            'p_name': name.text.trim(),
            'p_amount': parsedAmount,
            'p_days': parsedDays,
            'p_active': active,
            'p_sort_order': plan?['sort_order'] ?? (plans.length + 1) * 10,
            'p_benefits': benefitList,
          },
        );
      }
      _snack(plan == null ? 'Plan creado.' : 'Plan actualizado.');
      await _load();
    } catch (e) {
      _snack('No se pudo guardar: ' + friendlyError(e));
    } finally {
      code.dispose();
      name.dispose();
      amount.dispose();
      days.dispose();
      benefits.dispose();
    }
  }

  Future<void> _deletePartnerPlan(Map<String, dynamic> plan) async {
    final partner = _selectedPartner();
    if (partner == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Borrar plan')),
        content: Text(
          'Se borrará «' +
              (plan['name']?.toString() ?? 'plan') +
              '» de ' +
              (partner['name']?.toString() ?? 'este sindicato') +
              '. Si ya tiene pagos, no se borra: desactívalo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supabase.rpc(
        'admin_subscription_partner_plan_delete_v1',
        params: {
          'p_id': plan['id'],
          'p_partner_id': partner['partner_id'],
        },
      );
      _snack('Plan borrado.');
      await _load();
    } catch (e) {
      _snack('No se pudo borrar: ' + friendlyError(e));
    }
  }

  Future<void> _saveSettings({
    required bool enabled,
    required bool enforce,
    required bool providerEnabled,
    required String qrValidity,
    String? trial,
  }) async {
    final zoneKey = selectedZoneKey;
    if (zoneKey == null) {
      _snack('Selecciona una zona.');
      return;
    }

    final partner = _selectedPartner();
    Map<String, dynamic>? selectedZone;
    for (final zone in zones) {
      if (zone['zone_key']?.toString() == zoneKey) {
        selectedZone = zone;
        break;
      }
    }
    // El proveedor de pagos es global de la zona: solo se revisa en General.
    final isBolivia = partner == null &&
        (selectedZone?['country']?.toString() ?? '').toLowerCase() == 'bolivia';

    if (enforce && settings['enforce_access'] != true) {
      final zoneName = settings['zone_name']?.toString() ?? zoneKey;
      final groupLabel = partner == null
          ? 'la zona $zoneName'
          : (partner['name']?.toString() ?? 'este sindicato');
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text('Exigir suscripción · ' + groupLabel)),
          content: Text(
            'Solo los conductores de ' + groupLabel + ' sin una suscripción vigente '
            'serán puestos offline. Los demás grupos no se modificarán.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Activar exigencia'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    if (isBolivia && providerEnabled && provider['configured'] != true) {
      _snack('Configura y verifica primero VeriPagos.');
      return;
    }
    if (isBolivia &&
        providerEnabled &&
        provider['status_endpoint_ready'] != true) {
      _snack(
        'Falta conectar el endpoint de verificación de estado QR antes de habilitar cobros.',
      );
      return;
    }

    setState(() => savingSettings = true);
    final saved = <String>[];
    try {
      if (partner == null) {
        await supabase.rpc(
          'admin_set_driver_subscription_zone_settings',
          params: {
            'p_zone_key': zoneKey,
            'p_enabled': enabled,
            'p_enforce_access': enforce,
          },
        );
        saved.add('mostrar y exigir planes');
        if (isBolivia) {
          await supabase.rpc(
            'admin_set_driver_subscription_provider_settings',
            params: {
              'p_provider_enabled': providerEnabled,
              'p_qr_validity': qrValidity,
            },
          );
          saved.add('QR Bolivia');
        }
        _snack('Configuración de la zona guardada.');
      } else {
        await supabase.rpc(
          'admin_subscription_partner_settings_set_v1',
          params: {
            'p_partner_id': partner['partner_id'],
            'p_enabled': enabled,
            'p_enforce_access': enforce,
          },
        );
        _snack('Configuración de ' + (partner['name']?.toString() ?? 'sindicato') + ' guardada.');
      }
      if (partner == null && trial != null && trial != trialSaved) await _saveTrialDays();
      await _load();
    } catch (e) {
      // Se vuelve a leer lo que hay en el servidor y se dice qué quedó.
      await _load();
      if (mounted) setState(() => settingsRevision++);
      _snack(saved.isEmpty
          ? 'No se pudo guardar: ${friendlyError(e)}'
          : 'Se guardó solo una parte: ${saved.join(' y ')}. El resto no: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => savingSettings = false);
    }
  }

  String trialSaved = '0';
  int settingsRevision = 0;

  Future<void> _saveTrialDays() async {
    final zoneKey = selectedZoneKey;
    final days = int.tryParse(trialDays.text.trim());
    if (zoneKey == null) return;
    if (days == null || days < 0 || days > 365) {
      _snack('Escribe un número de días entre 0 y 365.');
      return;
    }
    try {
      await supabase.rpc(
        'admin_driver_trial_days_set_v1',
        params: {'p_zone_key': zoneKey, 'p_days': days},
      );
      trialSaved = '$days';
      _snack(days == 0
          ? 'Regalo de bienvenida desactivado.'
          : 'Los conductores nuevos recibirán $days días gratis al ser aprobados.');
    } catch (e) {
      await _load();
      _snack('Lo demás quedó guardado, pero los días gratis no: ${friendlyError(e)}');
    }
  }

  Future<void> _grantGift(Map<String, dynamic> driver) async {
    if (await grantDriverGift(context, channel: widget.channel, driver: driver, defaultDays: trialDays.text.trim())) await _load();
  }

  // La vigencia la calcula el servidor (remaining_seconds); no depende del reloj del teléfono.
  bool _hasActiveSubscription(Map<String, dynamic> driver) {
    final remaining = int.tryParse(driver['remaining_seconds']?.toString() ?? '') ?? 0;
    return driver['plan_id'] != null && remaining > 0;
  }

  Future<void> _removeSubscription(Map<String, dynamic> driver) async {
    if (await removeDriverSubscription(context, channel: widget.channel, driver: driver)) await _load();
  }

  Future<void> _assignPlan(Map<String, dynamic> driver) async {
    if (await assignDriverPlan(context, channel: widget.channel, driver: driver, plans: plans, money: _money)) await _load();
  }

  String _driverName(Map<String, dynamic> driver) => driver['full_name']?.toString().trim().isNotEmpty == true
      ? driver['full_name'].toString()
      : driver['email']?.toString() ?? 'Conductor';

  Widget _driverRow(Map<String, dynamic> driver) {
    final id = driver['driver_id']?.toString();
    final hasGift = gifts.containsKey(id);
    final active = _hasActiveSubscription(driver);
    final name = _driverName(driver);
    final plan = hasGift
        ? 'Regalo de bienvenida (${gifts[id]!['gift_days'] ?? ''} días)'
        : (driver['plan_name']?.toString() ?? 'Sin plan').replaceFirst('Plan ', '');
    final left = _remaining(driver['expires_at']);
    return AdminRow(
      leading: PersonAvatar(name),
      title: name,
      subtitle: left == 'Sin plan' ? plan : '$plan · $left',
      buttons: [
        if (widget.canEdit)
          AdminSmallButtons(child: OutlinedButton(
              onPressed: () => _assignPlan(driver), child: Text(driver['plan_id'] == null ? 'Asignar' : 'Cambiar'))),
      ],
      actions: [
        if (widget.canEdit && !hasGift && !active)
          PeopleAction(Icons.card_giftcard_rounded, 'Dar regalo', () => _grantGift(driver)),
        if (widget.canEdit && active)
          PeopleAction(Icons.cancel_outlined, 'Quitar', () => _removeSubscription(driver), danger: true),
      ],
    );
  }

  Widget _planCard(Map<String, dynamic> plan) {
    final using = drivers.where((d) => _hasActiveSubscription(d) && '${d['plan_id']}' == '${plan['id']}').length;
    final days = int.tryParse('${plan['days']}') ?? 0;
    return AdminCard(
      title: plan['name']?.toString() ?? 'Plan',
      trailing: !widget.canEdit
          ? null
          : AdminRowMenu([
              PeopleAction(Icons.edit_rounded, 'Editar plan', () => _editPlan(plan)),
              if (_selectedPartner() != null)
                PeopleAction(Icons.delete_outline_rounded, 'Borrar', () => _deletePartnerPlan(plan), danger: true),
            ]),
      children: [
        Text(_money(plan['amount'], plan['currency_code']?.toString()),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: svInk)),
        Text(
            '${days == 1 ? '1 día' : '$days días'} · $using ${using == 1 ? 'conductor' : 'conductores'}'
            '${plan['active'] == false ? ' · Inactivo' : ''}',
            style: const TextStyle(fontSize: 12.5, color: svGray)),
        for (final benefit in _benefits(plan).take(4))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.check_rounded, size: 14, color: svInk)),
              const SizedBox(width: 4),
              Expanded(child: Text(benefit, style: const TextStyle(fontSize: 12))),
            ]),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());

    Map<String, dynamic>? selectedZone;
    for (final zone in zones) {
      if (zone['zone_key']?.toString() == selectedZoneKey) {
        selectedZone = zone;
        break;
      }
    }
    final methods = _maps(selectedZone?['payment_methods'])
        .where((m) => m['enabled'] != false && m['use_subscriptions'] == true)
        .toList();
    final zoneName = settings['zone_name']?.toString() ?? selectedZoneKey ?? 'Zona';
    final channelLabel = widget.channel == 'preview' ? 'Prueba' : 'Producción';
    final general = selectedGroup == 'general';
    final withPlan = drivers.where(_hasActiveSubscription).length;

    return AdminModulePage(
      onRefresh: _load,
      children: [
        if (error != null)
          moneyError(error!, _load),
        if (partnerGroups.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AdminDropdownField<String>(
              initialValue: selectedGroup,
              decoration: const InputDecoration(isDense: true, labelText: 'Tarifas y cobro de'),
              items: [
                const DropdownMenuItem<String>(value: 'general', child: Text('General · conductores sin sindicato')),
                for (final partner in partnerGroups)
                  DropdownMenuItem<String>(
                    value: partner['partner_id']?.toString(),
                    child: Text('${partner['name'] ?? 'Sindicato'}'
                        '${partner['status'] == 'active' ? '' : ' · ${partner['status'] ?? ''}'}'),
                  ),
              ],
              onChanged: savingSettings
                  ? null
                  : (value) {
                      if (value == null || value == selectedGroup) return;
                      setState(() {
                        selectedGroup = value;
                        _applyGroupView();
                      });
                    },
            ),
          ),
        LayoutBuilder(builder: (_, box) {
          final per = box.maxWidth < 560 ? 1 : box.maxWidth < 860 ? 2 : 3;
          // Las de una misma fila miden lo mismo.
          return Column(children: [
            for (var i = 0; i < plans.length; i += per)
              AdminEqualRow(gap: 12, children: [
                for (var k = i; k < i + per; k++) k < plans.length ? _planCard(plans[k]) : const SizedBox.shrink(),
              ]),
          ]);
        }),
        if (plans.isEmpty)
          const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('No hay planes configurados.')),
        if (widget.canEdit)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              AdminSmallButtons(child: OutlinedButton.icon(
                onPressed: selectedZoneKey == null ? null : () => _editPlan(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nuevo plan'),
              )),
              if (plans.isEmpty)
                TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Recargar planes')),
            ]),
          ),
        _SettingsCard(
          key: ValueKey('settings-$selectedGroup-$settingsRevision'),
          enabled: settings['enabled'] == true,
          enforce: settings['enforce_access'] == true,
          providerEnabled: settings['provider_enabled'] == true,
          providerConfigured: provider['configured'] == true,
          qrValidity: settings['qr_validity']?.toString() ?? '0/00:15',
          showQrProvider: general && methods.any((m) => m['provider_key']?.toString() == 'veripagos_qr'),
          saving: savingSettings,
          canEdit: widget.canEdit,
          trialDays: general ? trialDays : null,
          onSave: _saveSettings,
          footer: [
            Text(methods.isEmpty
                ? 'Configurando $zoneName. Todavía no hay métodos habilitados para pagar suscripciones.'
                : 'Configurando $zoneName. Métodos de suscripción: '
                    '${methods.map((m) => m['display_name'] ?? m['provider_key'] ?? 'Método').join(', ')}.',
                style: const TextStyle(fontSize: 12.5, color: svGray)),
          ],
          editMethods: !widget.canEdit
              ? null
              : TextButton.icon(
                  onPressed: selectedZone == null
                      ? null
                      : () async {
                          final changed = await showAdminZonePaymentMethodsEditor(context, selectedZone!);
                          if (changed && mounted) await _load();
                        },
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Editar métodos de suscripción'),
                ),
        ),
        AdminBoard<Map<String, dynamic>>(
          title: 'Conductores de $channelLabel · $withPlan con plan',
          rows: drivers,
          searchHint: 'Buscar conductor',
          searchText: (d) => '${d['full_name']} ${d['email']} ${d['phone']}',
          empty: 'No hay conductores de $channelLabel para mostrar.',
          emptyIcon: Icons.drive_eta_rounded,
          tabs: [
            AdminBoardTab('all', 'Todos', (_) => true),
            AdminBoardTab('with', 'Con regalo', (d) => gifts.containsKey('${d['driver_id']}')),
            AdminBoardTab('without', 'Sin regalo', (d) => !gifts.containsKey('${d['driver_id']}')),
          ],
          row: (_, d) => _driverRow(d),
        ),
      ],
    );
  }
}

class _SettingsCard extends StatefulWidget {
  final bool enabled;
  final bool enforce;
  final bool providerEnabled;
  final bool providerConfigured;
  final String qrValidity;
  final bool showQrProvider;
  final bool saving;
  final bool canEdit;

  /// Solo el grupo general regala días.
  final TextEditingController? trialDays;
  final List<Widget> footer;

  /// Va junto a «Guardar».
  final Widget? editMethods;
  final Future<void> Function({
    required bool enabled,
    required bool enforce,
    required bool providerEnabled,
    required String qrValidity,
    String? trial,
  }) onSave;

  const _SettingsCard({
    super.key,
    required this.enabled,
    required this.enforce,
    required this.providerEnabled,
    required this.providerConfigured,
    required this.qrValidity,
    required this.showQrProvider,
    required this.saving,
    required this.canEdit,
    required this.trialDays,
    required this.footer,
    this.editMethods,
    required this.onSave,
  });

  @override
  State<_SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<_SettingsCard> {
  late bool enabled;
  late bool enforce;
  late bool providerEnabled;
  late TextEditingController validity;

  @override
  void initState() {
    super.initState();
    enabled = widget.enabled;
    enforce = widget.enforce;
    providerEnabled = widget.providerEnabled;
    validity = TextEditingController(text: widget.qrValidity);
  }

  @override
  void didUpdateWidget(covariant _SettingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) enabled = widget.enabled;
    if (oldWidget.enforce != widget.enforce) enforce = widget.enforce;
    if (oldWidget.providerEnabled != widget.providerEnabled) {
      providerEnabled = widget.providerEnabled;
    }
    if (oldWidget.qrValidity != widget.qrValidity) {
      validity.text = widget.qrValidity;
    }
  }

  @override
  void dispose() {
    validity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminCard(title: 'Cómo funcionan', children: [
        AdminSwitchTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar los planes al conductor'),
          subtitle: const Text('Permite ver planes y contador sin bloquear la operación.'),
          value: enabled,
          onChanged: widget.canEdit ? (v) => setState(() => enabled = v) : null,
        ),
        AdminSwitchTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Exigir plan para trabajar'),
          subtitle: const Text('Sin plan vigente no puede conectarse ni ofertar.'),
          value: enforce,
          onChanged: widget.canEdit ? (v) => setState(() => enforce = v) : null,
        ),
        if (widget.showQrProvider) ...[
          AdminSwitchTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Habilitar QR Bolivia'),
            subtitle: Text(widget.providerConfigured
                ? 'VeriPagos tiene configuración guardada.'
                : 'Primero completa la conexión con VeriPagos en Formas de pago.'),
            value: providerEnabled,
            onChanged: widget.canEdit && widget.providerConfigured ? (v) => setState(() => providerEnabled = v) : null,
          ),
          TextField(
            controller: validity,
            enabled: widget.canEdit,
            decoration: const InputDecoration(labelText: 'Vigencia QR', helperText: 'Ej.: 0/00:15'),
          ),
        ],
        if (widget.trialDays != null) ...[
          const SizedBox(height: 10),
          TextField(
            controller: widget.trialDays,
            enabled: widget.canEdit,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Días gratis al entrar',
              helperText: 'Se activan al aprobar a un conductor nuevo. 0 para desactivarlo.',
            ),
          ),
        ],
        const SizedBox(height: 10),
        ...widget.footer,
        if (widget.canEdit) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (widget.editMethods != null) widget.editMethods!,
            FilledButton.icon(
              onPressed: widget.saving
                  ? null
                  : () => widget.onSave(
                        enabled: enabled,
                        enforce: enforce,
                        providerEnabled: providerEnabled,
                        qrValidity: validity.text.trim(),
                        trial: widget.trialDays?.text.trim(),
                      ),
              icon: const Icon(Icons.save_rounded),
              label: const Text('Guardar'),
            ),
          ]),
        ],
      ]);
}
