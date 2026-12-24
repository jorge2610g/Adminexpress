import 'package:flutter/material.dart';

import 'admin_module_ui.dart';

import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

/// Texto del método de cobro que eligió el conductor.
String withdrawalMethodLabel(String? raw) => switch (raw) {
      'bank' => 'Cuenta bancaria',
      'qr' => 'QR',
      'cash' => 'Efectivo',
      _ => raw ?? '',
    };

/// Reglas de retiro de saldo de los conductores de la zona: monto mínimo y
/// máximo, cuántos retiros por día/semana/mes y comisión. Se guardan por zona.
/// Un campo de límite vacío significa «sin límite».
class AdminWithdrawalSettingsCard extends StatefulWidget {
  const AdminWithdrawalSettingsCard({
    super.key,
    required this.zoneId,
    required this.canEdit,
  });

  final String zoneId;
  final bool canEdit;

  @override
  State<AdminWithdrawalSettingsCard> createState() =>
      _AdminWithdrawalSettingsCardState();
}

class _AdminWithdrawalSettingsCardState
    extends State<AdminWithdrawalSettingsCard> {
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _day = TextEditingController();
  final _week = TextEditingController();
  final _month = TextEditingController();
  final _fee = TextEditingController();
  bool _feeEnabled = false;
  String _feeType = 'fixed';
  String _currency = '';
  bool _open = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminWithdrawalSettingsCard old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId) _load();
  }

  @override
  void dispose() {
    for (final c in [_min, _max, _day, _week, _month, _fee]) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(Object? v) {
    if (v == null) return '';
    final n = v is num ? v.toDouble() : double.tryParse('$v');
    if (n == null) return '';
    return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await supabase.rpc('admin_wallet_withdrawal_settings_v1',
          params: {'p_zone_id': widget.zoneId});
      final m = Map<String, dynamic>.from(r as Map);
      if (!mounted) return;
      setState(() {
        _currency = m['currency_code']?.toString() ?? '';
        _min.text = _fmt(m['min_amount']);
        _max.text = _fmt(m['max_amount']);
        _day.text = _fmt(m['max_per_day']);
        _week.text = _fmt(m['max_per_week']);
        _month.text = _fmt(m['max_per_month']);
        _feeEnabled = m['fee_enabled'] == true;
        _feeType = m['fee_type']?.toString() == 'percent' ? 'percent' : 'fixed';
        _fee.text = _fmt(m['fee_value'] ?? 0);
        if (_fee.text.isEmpty) _fee.text = '0';
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = friendlyError(e);
          _loading = false;
        });
      }
    }
  }

  double? _money(TextEditingController c) => parseAdminMoney(c.text, _currency)?.toDouble();

  int? _i(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> _save() async {
    final min = _money(_min);
    if (min == null || min <= 0) {
      _toast('Escribe un monto mínimo mayor que cero.');
      return;
    }
    final percent = double.tryParse(_fee.text.trim().replaceAll(',', '.'));
    final fee = _feeType == 'percent' ? percent : _money(_fee);
    if ((_max.text.trim().isNotEmpty && _money(_max) == null) || (_fee.text.trim().isNotEmpty && fee == null)) {
      _toast('Revisa el monto máximo y la comisión.');
      return;
    }
    setState(() => _saving = true);
    try {
      await supabase.rpc('admin_set_wallet_withdrawal_settings_v1', params: {
        'p_zone_id': widget.zoneId,
        'p_min_amount': min,
        'p_max_amount': _max.text.trim().isEmpty ? null : _money(_max),
        'p_max_per_day': _day.text.trim().isEmpty ? null : _i(_day),
        'p_max_per_week': _week.text.trim().isEmpty ? null : _i(_week),
        'p_max_per_month': _month.text.trim().isEmpty ? null : _i(_month),
        'p_fee_enabled': _feeEnabled,
        'p_fee_type': _feeType,
        'p_fee_value': fee ?? 0,
      });
      _toast('Reglas de retiro guardadas.');
      await _load();
    } catch (e) {
      _toast(friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Widget _field(String label, TextEditingController c, {String? hint}) =>
      SizedBox(
        width: 160,
        child: TextField(
          controller: c,
          enabled: widget.canEdit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('withdrawal-settings-card'),
      child: ExpansionTile(
        initiallyExpanded: false,
        onExpansionChanged: (v) => setState(() => _open = v),
        trailing: Icon(_open ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
            size: 20, color: const Color(0xFF64748B)),
        title: const Text('Reglas de retiro de los conductores',
            style: TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(_loading
            ? 'Cargando…'
            : _error != null
            ? 'No se pudo cargar'
            : 'Mínimo ${adminMoney(num.tryParse(_min.text) ?? 0, _currency)} · comisión ${_feeEnabled ? 'sí' : 'no'}'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ...[
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Reintentar')),
          ],
          if (_error == null && !_loading) ...[
            const Text(
              'Solo se puede retirar lo que Express carga al conductor por cupones y viajes gratis de pasajeros. '
              'Recargas y bonos no se retiran. Deja un límite vacío para no limitarlo.',
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _field('Monto mínimo ($_currency)', _min),
              _field('Monto máximo ($_currency)', _max, hint: 'Sin límite'),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _field('Retiros por día', _day, hint: 'Sin límite'),
              _field('Retiros por semana', _week, hint: 'Sin límite'),
              _field('Retiros por mes', _month, hint: 'Sin límite'),
            ]),
            const SizedBox(height: 8),
            AdminSwitchTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cobrar comisión por retiro'),
              value: _feeEnabled,
              onChanged:
                  widget.canEdit ? (v) => setState(() => _feeEnabled = v) : null,
            ),
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'fixed', label: Text('Monto fijo')),
                  ButtonSegment(value: 'percent', label: Text('Porcentaje')),
                ],
                selected: {_feeType},
                onSelectionChanged: widget.canEdit
                    ? (s) => setState(() => _feeType = s.first)
                    : null,
              ),
              _field(_feeType == 'percent' ? 'Comisión (%)' : 'Comisión ($_currency)', _fee),
            ]),
            const SizedBox(height: 4),
            const Text('Hoy la comisión es 0. Más adelante basta con activarla y poner el valor.',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 12),
            if (widget.canEdit)
              FilledButton(
                key: const ValueKey('withdrawal-settings-save'),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Guardando…' : 'Guardar reglas'),
              )
            else
              const Text('Solo el administrador principal puede cambiar estas reglas.'),
          ],
        ],
      ),
    );
  }
}

/// Ruta del QR adjunto a un retiro, si lo hay.
String? withdrawalQrPath(Object? details) {
  if (details is! Map) return null;
  final path = details['qr_path']?.toString().trim() ?? '';
  return path.isEmpty ? null : path;
}

/// Muestra la imagen del QR que subió el conductor (enlace temporal de 5 minutos).
Future<void> showWithdrawalQr(BuildContext context, String path) async {
  try {
    final url = await supabase.storage.from('withdrawal-qr').createSignedUrl(path, 300);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('QR del conductor')),
        content: SizedBox(
          width: 360,
          child: InteractiveViewer(
            child: Image.network(url, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text('No se pudo abrir la imagen.')),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }
}
