import 'package:flutter/material.dart';

import 'core/admin_controls.dart';
import 'admin_control_sections.dart' show showAdminZonePaymentMethodsEditor;
import 'admin_debt_management.dart';
import 'admin_environment_store.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart';
import 'admin_people_board.dart';
import 'admin_rules.dart';
import 'admin_services_model.dart';
import 'admin_withdrawal_settings.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

// Formas de pago: qué se puede usar, las pasarelas, cuánto se puede deber y la billetera.

class MoneyMethodsTab extends StatefulWidget {
  const MoneyMethodsTab({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.countryCode,
    required this.zoneName,
    required this.canEdit,
    this.central = false,
    this.canEditRules = false,
    this.canDebtLimits = false,
    this.canWithdrawalRules = false,
    this.walletRules = const [],
    this.allowPreview = true,
    MoneyRpc? rpc,
  }) : rpc = rpc ?? moneyRpc;

  final String channel;
  final String zoneId;
  final String? countryCode;
  final String zoneName;
  final bool canEdit;

  /// Métodos, pasarelas e interruptores: solo administración central.
  final bool central;
  final bool canEditRules;

  /// Topes de deuda (payments.debt_limits) y reglas de retiro (super administrador).
  final bool canDebtLimits, canWithdrawalRules;
  final List<AdminRuleGroup> walletRules;
  final bool allowPreview;
  final MoneyRpc rpc;

  @override
  State<MoneyMethodsTab> createState() => _MoneyMethodsTabState();
}

class _MoneyMethodsTabState extends State<MoneyMethodsTab> {
  Map<String, dynamic>? zone;
  Map<String, dynamic> mercadoPago = const {}, veripagos = const {};
  bool loading = true, saving = false, providerBusy = false;
  Object? error;
  final Set<String> savingZonePayments = <String>{};
  final Set<String> savingMercadoPagoZones = <String>{};

  AdminEnvironmentStore get _environment => const AdminEnvironmentStore('production');

  @override
  void initState() {
    super.initState();
    if (widget.central) _reload();
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  bool _has(String provider) =>
      moneyRows(zone?['payment_methods']).any((m) => m['provider_key'] == provider && m['enabled'] != false) ||
      zone?['payment_provider'] == provider;

  Future<void> _reload() async {
    try {
      final zones = moneyRows(await widget.rpc('admin_zone_list_for_country', {'p_country_code': widget.countryCode}))
          .where((z) => '${z['id']}' == widget.zoneId);
      zone = zones.isEmpty ? null : zones.first;
      if (_has('mercado_pago')) {
        try {
          final response = await supabase.functions.invoke('zone-payment-admin', body: {'action': 'get', 'zone_id': widget.zoneId});
          mercadoPago = moneyMap(response.data);
        } catch (e) {
          mercadoPago = {'ok': false, 'configured': false, 'error': e.toString()};
        }
      }
      if (_has('veripagos_qr')) {
        final response = await supabase.functions.invoke('driver-subscription-admin', body: const {'action': 'get'});
        veripagos = moneyMap(response.data);
      }
      error = null;
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _setZonePaymentEnabled(
    Map<String, dynamic> zone,
    bool enabled,
  ) async {
    final id = zone['id']?.toString();
    if (id == null || id.isEmpty || savingZonePayments.contains(id)) return;
    final methods = moneyRows(zone['payment_methods']);
    if (methods.isEmpty) {
      _say('Esta zona todavía no tiene métodos configurados.');
      return;
    }

    final city = '${zone['name'] ?? 'la ciudad'}';
    final uses = [
      for (final (key, label) in const [('use_rides', 'viajes'), ('use_delivery', 'envíos y pedidos'), ('use_subscriptions', 'planes de conductores'), ('use_wallet', 'recargas de billetera')])
        if (methods.any((m) => m[key] == true)) label,
    ].join(', ');
    final names = [for (final m in methods) '${m['display_name'] ?? m['provider_key']}'];
    final sure = await adminConfirm(context,
        title: enabled ? 'Encender cobros en $city' : 'Apagar cobros en $city',
        text: enabled
            ? 'En $city se volverá a poder pagar con ${names.join(', ')}${uses.isEmpty ? '' : ' en $uses'}.'
            : 'En $city dejará de funcionar el pago con ${names.join(', ')}${uses.isEmpty ? '' : ' en $uses'}.',
        action: enabled ? 'Encender' : 'Apagar',
        danger: !enabled);
    if (!sure || !mounted) return;

    setState(() => savingZonePayments.add(id));
    var saved = 0;
    try {
      for (final method in methods) {
        if (_environment.isPreview) {
          await _environment.previewUpsert(
            'zone_payment_methods',
            AdminEnvironmentStore.recordKey(
              method,
              fallback: id + ':' + (method['provider_key'] ?? '').toString(),
            ),
            <String, dynamic>{
              ...method,
              'zone_id': id,
              'enabled': enabled,
            },
          );
        } else {
          await supabase.rpc(
            'admin_upsert_zone_payment_method',
            params: {
              'p_zone_id': id,
              'p_provider_key': method['provider_key'],
              'p_enabled': enabled,
              'p_use_rides': method['use_rides'] == true,
              'p_use_delivery': method['use_delivery'] == true,
              'p_use_subscriptions': method['use_subscriptions'] == true,
              'p_use_wallet': method['use_wallet'] == true,
              'p_is_primary': method['is_primary'] == true,
              'p_sort_order': method['sort_order'] ?? 100,
            },
          );
        }
        saved++;
      }
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? 'Método de pago habilitado para ${zone['name'] ?? 'la zona'}.'
                : 'Método de pago deshabilitado para ${zone['name'] ?? 'la zona'}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      await _reload();
      _say(saved == 0
          ? 'No se guardó ningún cambio: ${friendlyError(e)}'
          : 'Se guardó solo una parte. ${enabled ? 'Encendidos' : 'Apagados'}: ${names.take(saved).join(', ')}. '
              'Sin cambiar: ${names.skip(saved).join(', ')}. ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => savingZonePayments.remove(id));
    }
  }

  Future<void> _configureMercadoPago(
    Map<String, dynamic> zone,
    Map<String, dynamic> state,
  ) async {
    final zoneId = zone['id']?.toString();
    if (zoneId == null || zoneId.isEmpty) return;

    final settings = state['settings'] is Map
        ? Map<String, dynamic>.from(state['settings'] as Map)
        : <String, dynamic>{};
    final publicKey = TextEditingController(
      text: settings['public_key']?.toString() ?? '',
    );
    final accessToken = TextEditingController();
    final hasToken = settings['has_access_token'] == true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(
          'Mercado Pago · ${zone['name'] ?? 'Zona'}',
        )),
        content: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Las credenciales se verifican desde el backend y el Access Token no se expone en la aplicación.',
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: publicKey,
                  decoration: const InputDecoration(
                    labelText: 'Public Key',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accessToken,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: hasToken
                        ? 'Access Token · dejar vacío para conservar'
                        : 'Access Token',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Usa las credenciales de producción de Mercado Pago Chile. Al guardar, Express verificará la cuenta antes de marcarlas como conectadas.',
                  style: TextStyle(fontSize: 12, color: svGray),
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
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.verified_rounded),
            label: const Text('Guardar y verificar'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) {
      publicKey.dispose();
      accessToken.dispose();
      return;
    }

    setState(() => savingMercadoPagoZones.add(zoneId));
    try {
      if (_environment.isPreview) {
        await _environment.previewUpsert(
          'zone_payment_credentials',
          zoneId + ':mercado_pago',
          <String, dynamic>{
            'zone_id': zoneId,
            'provider_key': 'mercado_pago',
            'configured': true,
            'credentials_configured': true,
            'public_key': publicKey.text.trim(),
            'has_access_token':
                accessToken.text.trim().isNotEmpty || hasToken,
            'verified': true,
            'nickname': 'Mercado Pago (Prueba)',
          },
        );
      } else {
        final response = await supabase.functions.invoke(
          'zone-payment-admin',
          body: {
            'action': 'save_and_verify',
            'zone_id': zoneId,
            'public_key': publicKey.text.trim(),
            'access_token': accessToken.text.trim(),
          },
        );
        final data = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (data['ok'] != true) {
          throw StateError(
            data['error']?.toString() ??
                'Mercado Pago no pudo verificar las credenciales.',
          );
        }
      }
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mercado Pago conectado y verificado para esta zona.'),
        ),
      );
    } catch (e) {
      if (mounted) _say(friendlyError(e));
    } finally {
      publicKey.dispose();
      accessToken.dispose();
      if (mounted) setState(() => savingMercadoPagoZones.remove(zoneId));
    }
  }

  Future<void> _verifyMercadoPago(Map<String, dynamic> zone) async {
    final zoneId = zone['id']?.toString();
    if (zoneId == null ||
        zoneId.isEmpty ||
        savingMercadoPagoZones.contains(zoneId)) {
      return;
    }
    setState(() => savingMercadoPagoZones.add(zoneId));
    try {
      if (_environment.isPreview) {
        final current = await _environment.previewGet(
          'zone_payment_credentials',
          recordKey: zoneId + ':mercado_pago',
        );
        await _environment.previewUpsert(
          'zone_payment_credentials',
          zoneId + ':mercado_pago',
          <String, dynamic>{
            ...current,
            'zone_id': zoneId,
            'provider_key': 'mercado_pago',
            'configured': true,
            'credentials_configured': true,
            'verified': true,
          },
        );
      } else {
        final response = await supabase.functions.invoke(
          'zone-payment-admin',
          body: {'action': 'verify', 'zone_id': zoneId},
        );
        final data = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (data['ok'] != true) {
          throw StateError(
            data['error']?.toString() ?? 'No se pudo verificar Mercado Pago.',
          );
        }
      }
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conexión Mercado Pago verificada.')),
      );
    } catch (e) {
      if (mounted) _say(friendlyError(e));
    } finally {
      if (mounted) setState(() => savingMercadoPagoZones.remove(zoneId));
    }
  }

  Future<void> _configureProvider() async {
    final data = veripagos['settings'] is Map
        ? Map<String, dynamic>.from(veripagos['settings'] as Map)
        : <String, dynamic>{};

    final user = TextEditingController(
      text: data['username']?.toString() ?? '',
    );
    final password = TextEditingController();
    final secret = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Conectar VeriPagos')),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Express ya tiene configuradas internamente las rutas oficiales '
                  'de VeriPagos. Solo ingresa las credenciales de API.',
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: user,
                  decoration: const InputDecoration(
                    labelText: 'Usuario Basic Auth',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: data['has_password'] == true
                        ? 'Contraseña · dejar vacía para conservar'
                        : 'Contraseña Basic Auth',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: secret,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: data['has_secret_key'] == true
                        ? 'Secret Key · dejar vacía para conservar'
                        : 'Secret Key',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Al verificar, Express generará un QR de prueba por Bs 0 '
                  'con vigencia de 1 minuto. No genera un cobro real.',
                  style: TextStyle(fontSize: 12, color: svGray),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.verified_rounded),
            label: const Text('Guardar y verificar conexión'),
          ),
        ],
      ),
    );

    if (ok != true) {
      user.dispose();
      password.dispose();
      secret.dispose();
      return;
    }

    setState(() => providerBusy = true);
    try {
      final response = await supabase.functions.invoke(
        'driver-subscription-admin',
        body: {
          'action': 'save_and_verify',
          'username': user.text.trim(),
          'password': password.text,
          'secret_key': secret.text,
        },
      );
      final responseData = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};

      if (responseData['ok'] != true ||
          responseData['connected'] != true) {
        throw StateError(
          responseData['error']?.toString() ??
              'No se pudo verificar la conexión',
        );
      }

      _say(
        'VeriPagos conectado: generación y verificación de pagos operativas.',
      );
      await _reload();
    } catch (e) {
      _say('No se pudo conectar con VeriPagos: ' + friendlyError(e));
    } finally {
      user.dispose();
      password.dispose();
      secret.dispose();
      if (mounted) setState(() => providerBusy = false);
    }
  }

  Future<void> _verifyProvider() async {
    setState(() => providerBusy = true);
    try {
      final response = await supabase.functions.invoke(
        'driver-subscription-admin',
        body: const {'action': 'verify'},
      );
      final responseData = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};

      if (responseData['ok'] != true ||
          responseData['connected'] != true) {
        throw StateError(
          responseData['error']?.toString() ??
              'No se pudo verificar la conexión',
        );
      }

      _say('Conexión VeriPagos verificada correctamente.');
      await _reload();
    } catch (e) {
      _say('VeriPagos no responde correctamente: ' + friendlyError(e));
    } finally {
      if (mounted) setState(() => providerBusy = false);
    }
  }

  Widget _gateway(String title, String status, {required bool ready, required List<Widget> buttons}) => AdminRow(
        icon: ready ? Icons.verified_rounded : Icons.error_outline_rounded,
        color: ready ? svGreen : svAmber,
        title: title,
        subtitle: status,
        buttons: widget.canEdit ? buttons : const [],
        last: true,
      );

  Widget _table(List<Map<String, dynamic>> methods) {
    const columns = [('Viajes', 'use_rides'), ('Envíos', 'use_delivery'), ('Planes', 'use_subscriptions'), ('Billetera', 'use_wallet')];
    Widget cell(Widget child, {bool first = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Align(alignment: first ? Alignment.centerLeft : Alignment.center, child: child),
        );
    const head = TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w800);
    return Table(
      columnWidths: const {0: FlexColumnWidth(2.4)},
      defaultColumnWidth: const FlexColumnWidth(),
      border: const TableBorder(horizontalInside: BorderSide(color: Color(0xFFEDF1F6))),
      children: [
        TableRow(children: [
          cell(const Text(''), first: true),
          for (final (label, _) in columns) cell(FittedBox(child: Text(label, style: head))),
        ]),
        for (final m in methods)
          TableRow(children: [
            cell(
                Text('${m['display_name'] ?? m['provider_key'] ?? 'Método'}${m['enabled'] == false ? ' (pausado)' : ''}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: svInk)),
                first: true),
            for (final (_, key) in columns)
              cell(m[key] == true && m['enabled'] != false
                  ? const Icon(Icons.check_rounded, size: 18, color: svGreen)
                  : const Text('—', style: TextStyle(color: svGray))),
          ]),
      ],
    );
  }

  List<Widget> _central() {
    final found = zone;
    if (loading) return const [PeopleSkeleton()];
    if (found == null) {
      return [
        moneyError(error == null ? 'No hay zonas configuradas.' : friendlyError(error), _reload),
      ];
    }
    final methods = moneyRows(found['payment_methods']);
    final enabled = methods.isNotEmpty ? methods.any((m) => m['enabled'] != false) : found['payment_enabled'] != false;
    final busy = savingZonePayments.contains(widget.zoneId) || savingMercadoPagoZones.contains(widget.zoneId) || providerBusy;
    final mpReady = mercadoPago['configured'] == true;
    final mpSettings = moneyMap(mercadoPago['settings']);
    final qrReady = veripagos['configured'] == true;
    final qrStored = veripagos['credentials_configured'] == true;
    return [
      if (error != null)
        moneyError(friendlyError(error), _reload),
      AdminCard(
        title: '${found['name'] ?? widget.zoneName}',
        subtitle: 'Qué se puede usar en cada cosa',
        trailing: !widget.canEdit
            ? null
            : AdminSmallButtons(child: OutlinedButton.icon(
                onPressed: () async {
                  final changed = await showAdminZonePaymentMethodsEditor(context, found, channel: widget.channel);
                  if (changed && mounted) _reload();
                },
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Editar'),
              )),
        children: [
          if (methods.isEmpty) const Text('Sin métodos activos') else _table(methods),
          if (methods.isNotEmpty)
            AdminSwitchTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cobros activos en la ciudad'),
              value: enabled,
              onChanged: !widget.canEdit || busy ? null : (v) => _setZonePaymentEnabled(found, v),
            ),
        ],
      ),
      if (_has('mercado_pago') || _has('veripagos_qr'))
        AdminCard(children: [
          if (_has('mercado_pago') && mercadoPago['error'] != null)
            moneyError('No se pudo comprobar Mercado Pago.', _reload)
          else if (_has('mercado_pago'))
            _gateway(
              mpReady ? 'Mercado Pago conectado' : 'Mercado Pago: falta conectar',
              '${mpSettings['nickname'] ?? mpSettings['account_email'] ?? ''}',
              ready: mpReady,
              buttons: [
                if (mercadoPago['credentials_configured'] == true)
                  AdminSmallButtons(child: TextButton(onPressed: busy ? null : () => _verifyMercadoPago(found), child: const Text('Comprobar'))),
                AdminSmallButtons(child: OutlinedButton(onPressed: busy ? null : () => _configureMercadoPago(found, mercadoPago), child: const Text('Credenciales'))),
              ],
            ),
          if (_has('veripagos_qr'))
            _gateway(
              qrReady ? 'QR Bolivia conectado' : 'QR Bolivia: sin conectar',
              qrReady
                  ? 'VeriPagos · credenciales guardadas y conexión verificada.'
                  : qrStored
                      ? 'VeriPagos · credenciales guardadas, falta comprobar la conexión.'
                      : 'VeriPagos · faltan las credenciales.',
              ready: qrReady,
              buttons: [
                if (qrStored) AdminSmallButtons(child: TextButton(onPressed: busy ? null : _verifyProvider, child: const Text('Comprobar'))),
                AdminSmallButtons(child: OutlinedButton(onPressed: busy ? null : _configureProvider, child: const Text('Credenciales'))),
              ],
            ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) => AdminModulePage(
        children: [
          if (widget.central) ..._central(),
          AdminDebtLimitsCard(zoneId: widget.zoneId, canEdit: widget.canDebtLimits, rpc: widget.rpc),
          AdminWithdrawalSettingsCard(zoneId: widget.zoneId, canEdit: widget.canWithdrawalRules),
          if (widget.central) const SizedBox(height: 12),
          if (widget.central)
            AdminRulesPage(
              embedded: true,
              icon: Icons.tune_rounded,
              title: '',
              subtitle: '',
              channel: 'production',
              zoneId: widget.zoneId,
              canEdit: widget.canEditRules,
              allowPreview: widget.allowPreview,
              pickEnvironment: true,
              groups: widget.walletRules,
            ),
        ],
      );
}
