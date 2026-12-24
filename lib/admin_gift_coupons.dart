import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'admin_csv_download.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';
import 'core/admin_zone_clock.dart';

const _blue = Color(0xFF155EEF);
const _ink = Color(0xFF101828);
const _muted = Color(0xFF667085);
const _line = Color(0xFFE4E7EC);
const _green = Color(0xFF0F4A35);
const _green2 = Color(0xFF0A3224);
const _red = Color(0xFFC0262D);
const _gold = Color(0xFFF2C14E);
const _snow = Color(0xFFFFFAF0);

String _num(num value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(2);

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Datos de una tanda de cupones de regalo: lo que lleva impreso cada tarjeta.
class GiftCardSpec {
  const GiftCardSpec({
    required this.discountType,
    required this.value,
    required this.maxDiscount,
    required this.endsAt,
    required this.message,
    required this.currency,
    required this.zoneLabel,
  });

  final String discountType; // percent | fixed
  final double value;
  final double? maxDiscount;
  final DateTime endsAt;
  final String message;
  final String currency;
  final String zoneLabel;

  String get bigText => discountType == 'percent'
      ? '${_num(value)}%'
      : '${_num(value)} $currency';

  String get legal {
    final cap = discountType == 'percent' && (maxDiscount ?? 0) > 0
        ? ' hasta ${_num(maxDiscount!)} $currency'
        : '';
    return 'Descuento$cap en un viaje. Válido hasta ${_date(endsAt)}'
        '${zoneLabel.isEmpty ? '' : ' en $zoneLabel'}. Se guarda en una sola cuenta.';
  }

  String get how =>
      '${message.trim().isEmpty ? 'Pide tu viaje' : message.trim()}. '
      'Entra a «Mis cupones», escribe este código y úsalo en tu viaje.';
}

/// Una tarjeta en pantalla (vista previa y lista).
class GiftCardView extends StatelessWidget {
  const GiftCardView({super.key, required this.spec, required this.code});

  final GiftCardSpec spec;
  final String code;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_green, _green2],
          ),
          border: Border.all(color: _gold, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              width: 16,
              decoration: const BoxDecoration(
                color: _red,
                border: Border(right: BorderSide(color: _gold, width: 2)),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  color: _snow,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    Image.asset('assets/branding/express_logo.png', height: 22),
                    const Spacer(),
                    const Text('CUPÓN DE REGALO',
                        style: TextStyle(
                            color: _red,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('FELIZ NAVIDAD',
                        style: TextStyle(
                            color: _gold,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6)),
                    const SizedBox(height: 2),
                    Text.rich(TextSpan(children: [
                      TextSpan(
                          text: spec.bigText,
                          style: const TextStyle(
                              color: _gold,
                              fontSize: 34,
                              fontWeight: FontWeight.w800)),
                      const TextSpan(
                          text: '  de descuento',
                          style: TextStyle(color: _snow, fontSize: 13)),
                    ])),
                    const SizedBox(height: 6),
                    Text(spec.how,
                        style: const TextStyle(color: _snow, fontSize: 12, height: 1.35)),
                    const SizedBox(height: 10),
                    Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0x44000000),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _gold),
                      ),
                      child: SelectableText(code,
                          style: const TextStyle(
                              color: _snow,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.2,
                              fontFamily: 'monospace')),
                    ),
                    const SizedBox(height: 8),
                    Text(spec.legal,
                        style: const TextStyle(color: Color(0xCCFFFAF0), fontSize: 10)),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Panel «Cupones de regalo»: genera una tanda, la imprime y muestra quién la cargó.
class AdminGiftCouponsPanel extends StatefulWidget {
  const AdminGiftCouponsPanel({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.currency,
    required this.zoneLabel,
    this.canEdit = true,
  });

  final bool canEdit;
  final String channel;
  final String? zoneId;
  final String currency;
  final String zoneLabel;

  @override
  State<AdminGiftCouponsPanel> createState() => _AdminGiftCouponsPanelState();
}

class _AdminGiftCouponsPanelState extends State<AdminGiftCouponsPanel> {
  final _campaign = TextEditingController(text: 'Navidad TikTok');
  final _qty = TextEditingController(text: '30');
  final _prefix = TextEditingController(text: 'EXP');
  final _value = TextEditingController(text: '30');
  final _cap = TextEditingController(text: '');
  final _message = TextEditingController(text: 'Feliz Navidad, pide tu viaje');
  String _type = 'percent';
  DateTime _endsAt = DateTime(DateTime.now().year + (DateTime.now().month == 12 ? 1 : 0), 1, 6);
  bool _busy = false;
  String _filter = 'all';
  List<String> _fresh = const [];
  GiftCardSpec? _freshSpec;
  late Future<List<Map<String, dynamic>>> _list;

  @override
  void initState() {
    super.initState();
    _list = _loadList();
    for (final c in [_value, _cap, _message]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void didUpdateWidget(covariant AdminGiftCouponsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zoneId != widget.zoneId || oldWidget.channel != widget.channel) {
      _fresh = const [];
      _freshSpec = null;
      _reload();
    }
  }

  @override
  void dispose() {
    for (final c in [_campaign, _qty, _prefix, _value, _cap, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _reload() => setState(() => _list = _loadList());

  Future<List<Map<String, dynamic>>> _loadList() async {
    final zone = widget.zoneId;
    if (zone == null) return <Map<String, dynamic>>[];
    final raw = await supabase.rpc('admin_gift_coupons_list_v1', params: {
      'p_zone_id': zone,
      'p_channel': widget.channel,
      'p_campaign': null,
      'p_limit': 500,
    });
    return raw is List
        ? raw.whereType<Map>().map((r) => Map<String, dynamic>.from(r)).toList()
        : <Map<String, dynamic>>[];
  }

  GiftCardSpec _spec() => GiftCardSpec(
        discountType: _type,
        value: double.tryParse(_value.text.replaceAll(',', '.')) ?? 0,
        maxDiscount: double.tryParse(_cap.text.replaceAll(',', '.')),
        endsAt: _endsAt,
        message: _message.text,
        currency: widget.currency,
        zoneLabel: widget.zoneLabel,
      );

  Future<void> _generate() async {
    final zone = widget.zoneId;
    if (zone == null) {
      _say('Elige una zona antes de generar cupones.');
      return;
    }
    final spec = _spec();
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    if (qty < 1 || qty > 500) {
      _say('La cantidad debe estar entre 1 y 500.');
      return;
    }
    if (spec.value <= 0 || (_type == 'percent' && spec.value > 100)) {
      _say(_type == 'percent'
          ? 'El porcentaje debe estar entre 1 y 100.'
          : 'El monto debe ser mayor que cero.');
      return;
    }
    setState(() => _busy = true);
    try {
      final end = DateTime(_endsAt.year, _endsAt.month, _endsAt.day, 23, 59, 59);
      final raw = await supabase.rpc('admin_gift_coupons_generate_v1', params: {
        'p_zone_id': zone,
        'p_channel': widget.channel,
        'p_campaign': _campaign.text.trim(),
        'p_qty': qty,
        'p_prefix': _prefix.text.trim(),
        'p_discount_type': _type,
        'p_value': spec.value,
        'p_max_discount': _type == 'percent' ? spec.maxDiscount : null,
        'p_ends_at': zoneInstant(end).toIso8601String(),
        'p_message': _message.text.trim(),
      });
      final codes = ((raw as Map)['codes'] as List).map((c) => c.toString()).toList();
      if (!mounted) return;
      setState(() {
        _fresh = codes;
        _freshSpec = spec;
      });
      _say('Se generaron ${codes.length} cupones.');
      _reload();
    } catch (error) {
      _say(friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List> _pdf(GiftCardSpec spec, List<String> codes) async {
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/PlusJakartaSans-ExtraBold.ttf'));
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'));
    final logo = pw.MemoryImage(
        (await rootBundle.load('assets/branding/express_logo.png')).buffer.asUint8List());
    const mm = PdfPageFormat.mm;
    const green = PdfColor.fromInt(0xFF0F4A35);
    const red = PdfColor.fromInt(0xFFC0262D);
    const gold = PdfColor.fromInt(0xFFF2C14E);
    const snow = PdfColor.fromInt(0xFFFFFAF0);

    pw.Widget card(String code) => pw.Container(
          width: 92 * mm,
          height: 62 * mm,
          decoration: pw.BoxDecoration(
            color: green,
            border: pw.Border.all(color: gold, width: 1),
          ),
          child: pw.Row(children: [
            pw.Container(width: 5 * mm, color: red),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                pw.Container(
                  color: snow,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 4 * mm, vertical: 2 * mm),
                  child: pw.Row(children: [
                    pw.Image(logo, height: 7 * mm),
                    pw.Spacer(),
                    pw.Text('CUPÓN DE REGALO',
                        style: pw.TextStyle(font: bold, fontSize: 7, color: red)),
                  ]),
                ),
                pw.Expanded(
                  child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(4 * mm, 2.5 * mm, 4 * mm, 2 * mm),
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Text('FELIZ NAVIDAD',
                        style: pw.TextStyle(font: bold, fontSize: 7, color: gold)),
                    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                      pw.Text(spec.bigText,
                          style: pw.TextStyle(font: bold, fontSize: 24, color: gold)),
                      pw.SizedBox(width: 2 * mm),
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2),
                        child: pw.Text('de descuento',
                            style: pw.TextStyle(font: regular, fontSize: 8, color: snow)),
                      ),
                    ]),
                    pw.SizedBox(height: 1.5 * mm),
                    pw.Text(spec.how,
                        style: pw.TextStyle(font: regular, fontSize: 7, color: snow)),
                    pw.Spacer(),
                    pw.Container(
                      width: double.infinity,
                      alignment: pw.Alignment.center,
                      padding: const pw.EdgeInsets.symmetric(vertical: 1.6 * mm),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: gold, width: 0.8),
                      ),
                      child: pw.Text(code,
                          style: pw.TextStyle(
                              font: bold, fontSize: 13, color: snow, letterSpacing: 1.5)),
                    ),
                    pw.SizedBox(height: 1.5 * mm),
                    pw.Text(spec.legal,
                        style: pw.TextStyle(font: regular, fontSize: 5.5, color: snow)),
                  ]),
                  ),
                ),
              ]),
            ),
          ]),
        );

    final doc = pw.Document();
    const perPage = 8;
    for (var start = 0; start < codes.length; start += perPage) {
      final chunk = codes.sublist(start, (start + perPage).clamp(0, codes.length));
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 9 * mm, vertical: 10 * mm),
        build: (_) => pw.Wrap(
          spacing: 4 * mm,
          runSpacing: 4 * mm,
          children: chunk.map(card).toList(),
        ),
      ));
    }
    return doc.save();
  }

  Future<void> _print(GiftCardSpec spec, List<String> codes) async {
    if (codes.isEmpty) return;
    try {
      final bytes = await _pdf(spec, codes);
      await Printing.layoutPdf(name: 'Cupones de regalo', onLayout: (_) async => bytes);
    } catch (error) {
      _say(friendlyError(error));
    }
  }

  void _csv(GiftCardSpec spec, List<String> codes) {
    final b = StringBuffer('codigo,descuento,vence\n');
    for (final c in codes) {
      b.writeln('$c,${spec.bigText},${_date(spec.endsAt)}');
    }
    adminDownloadTextFile('cupones-de-regalo.csv', b.toString());
  }

  Future<void> _copy(List<String> codes) async {
    await Clipboard.setData(ClipboardData(text: codes.join('\n')));
    _say('Códigos copiados.');
  }

  GiftCardSpec _specFromRow(Map<String, dynamic> r) => GiftCardSpec(
        discountType: (r['discount_type'] ?? 'percent').toString(),
        value: double.tryParse((r['value'] ?? '0').toString()) ?? 0,
        maxDiscount: double.tryParse((r['max_discount'] ?? '').toString()),
        endsAt: zoneParse(r['ends_at']) ?? _endsAt,
        message: _message.text,
        currency: widget.currency,
        zoneLabel: widget.zoneLabel,
      );

  static String _statusLabel(String s) => switch (s) {
        'available' => 'Sin cargar',
        'claimed' => 'En una cuenta',
        'reserved' => 'En un viaje',
        'used' => 'Usado en viaje',
        'expired' => 'Vencido',
        _ => s,
      };

  static Color _statusColor(String s) => switch (s) {
        'available' => const Color(0xFF2F7D4F),
        'claimed' => const Color(0xFFB7791F),
        'reserved' => _blue,
        'used' => const Color(0xFFA3412F),
        _ => _muted,
      };

  @override
  Widget build(BuildContext context) {
    if (widget.zoneId == null) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Text('Elige una zona para generar y ver cupones de regalo.',
            style: TextStyle(color: _muted)),
      );
    }
    final spec = _spec();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth > 860;
        final form = _form();
        final preview = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Así se verá cada tarjeta',
              style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 8),
          GiftCardView(spec: spec, code: '${_prefix.text.toUpperCase()}-XXXX-XXXX'),
        ]);
        return wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: form),
                const SizedBox(width: 18),
                Expanded(child: preview),
              ])
            : Column(children: [form, const SizedBox(height: 16), preview]);
      }),
      if (_fresh.isNotEmpty && _freshSpec != null) ...[
        const SizedBox(height: 20),
        _freshBox(_freshSpec!, _fresh),
      ],
      const SizedBox(height: 22),
      _statusSection(),
    ]);
  }

  Widget _field(String label, TextEditingController c,
          {TextInputType? keyboard, String? hint, int? maxLength}) =>
      TextField(
        controller: c,
        keyboardType: keyboard,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          isDense: true,
        ),
      );

  Widget _form() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Nueva tanda de cupones de regalo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 4),
          Text(
              'Cada código se guarda en una sola cuenta: la primera persona que lo escribe se lo queda. Zona: ${widget.zoneLabel.isEmpty ? 'la zona elegida' : widget.zoneLabel}.',
              style: const TextStyle(color: _muted, fontSize: 12.5)),
          const SizedBox(height: 14),
          _field('Nombre de la campaña', _campaign, maxLength: 60),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: _field('Cuántos cupones', _qty, keyboard: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: _field('Inicio del código', _prefix, maxLength: 8)),
          ]),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'percent', label: Text('Porcentaje')),
              ButtonSegment(value: 'fixed', label: Text('Monto fijo')),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              _value.text = _type == 'percent' ? '30' : '2000';
            }),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: _field(
                    _type == 'percent' ? 'Descuento (%)' : 'Descuento (${widget.currency})',
                    _value,
                    keyboard: const TextInputType.numberWithOptions(decimal: true))),
            const SizedBox(width: 10),
            Expanded(
                child: _field('Tope por viaje (${widget.currency})', _cap,
                    hint: 'Sin tope',
                    keyboard: const TextInputType.numberWithOptions(decimal: true))),
          ]),
          if (_type == 'fixed')
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                  'Monto fijo = se descuentan esos pesos del viaje (no es un precio final fijo). El tope solo aplica al porcentaje.',
                  style: TextStyle(color: _muted, fontSize: 12)),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _endsAt,
                firstDate: DateTime.now(),
                lastDate: DateTime(2100),
              );
              if (picked != null) setState(() => _endsAt = picked);
            },
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text('Válido hasta ${_date(_endsAt)}'),
          ),
          const SizedBox(height: 12),
          _field('Mensaje de la tarjeta', _message, maxLength: 120),
          const SizedBox(height: 14),
          if (widget.canEdit) FilledButton.icon(
            onPressed: _busy ? null : _generate,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.card_giftcard),
            label: Text(_busy ? 'Generando…' : 'Generar cupones'),
          ),
        ]),
      );

  Widget _freshBox(GiftCardSpec spec, List<String> codes) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          border: Border.all(color: const Color(0xFFBBF7D0)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${codes.length} cupones listos',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 4),
          const Text(
              'Imprime las tarjetas (8 por hoja), baja la lista o copia los códigos para repartirlos.',
              style: TextStyle(color: _muted, fontSize: 12.5)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
                onPressed: () => _print(spec, codes),
                icon: const Icon(Icons.print_outlined),
                label: const Text('Imprimir tarjetas (PDF)')),
            OutlinedButton.icon(
                onPressed: () => _csv(spec, codes),
                icon: const Icon(Icons.download_outlined),
                label: const Text('Bajar lista (CSV)')),
            OutlinedButton.icon(
                onPressed: () => _copy(codes),
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copiar códigos')),
          ]),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: codes
                .take(6)
                .map((c) => SizedBox(width: 340, child: GiftCardView(spec: spec, code: c)))
                .toList(),
          ),
          if (codes.length > 6)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Se muestran 6 de ${codes.length}; el PDF incluye todas.',
                  style: const TextStyle(color: _muted, fontSize: 12)),
            ),
        ]),
      );

  Widget _statusSection() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _list,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
                padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return Text('No se pudo cargar la lista: ${friendlyError(snap.error)}',
                style: const TextStyle(color: _muted));
          }
          final rows = snap.data ?? const <Map<String, dynamic>>[];
          int count(String s) => rows.where((r) => r['status'] == s).length;
          final shown = rows
              .where((r) => _filter == 'all' || r['status'] == _filter)
              .take(200)
              .toList();
          final loose = rows.where((r) => r['status'] == 'available').toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(
                  child: Text('Estado de los cupones de regalo',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink))),
              IconButton(
                  tooltip: 'Actualizar',
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh)),
            ]),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in const [
                ('all', 'Todos'),
                ('available', 'Sin cargar'),
                ('claimed', 'En una cuenta'),
                ('used', 'Usados'),
                ('expired', 'Vencidos'),
              ])
                ChoiceChip(
                  label: Text(
                      '${f.$2} (${f.$1 == 'all' ? rows.length : count(f.$1)})'),
                  selected: _filter == f.$1,
                  onSelected: (_) => setState(() => _filter = f.$1),
                ),
            ]),
            if (loose.isNotEmpty) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _print(_specFromRow(loose.first),
                    loose.map((r) => r['code'].toString()).toList()),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: Text('Imprimir los ${loose.length} que siguen sin cargar'),
              ),
            ],
            const SizedBox(height: 8),
            if (shown.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Todavía no hay cupones de regalo en esta vista.',
                      style: TextStyle(color: _muted)))
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Código')),
                    DataColumn(label: Text('Campaña')),
                    DataColumn(label: Text('Descuento')),
                    DataColumn(label: Text('Estado')),
                    DataColumn(label: Text('Cuenta')),
                    DataColumn(label: Text('Vence')),
                  ],
                  rows: shown.map((r) {
                    final s = (r['status'] ?? '').toString();
                    final spec = _specFromRow(r);
                    return DataRow(cells: [
                      DataCell(SelectableText(r['code'].toString(),
                          style: const TextStyle(fontFamily: 'monospace'))),
                      DataCell(Text((r['campaign'] ?? '').toString())),
                      DataCell(Text(spec.bigText)),
                      DataCell(Text(_statusLabel(s),
                          style: TextStyle(
                              color: _statusColor(s), fontWeight: FontWeight.w700))),
                      DataCell(Text((r['claimed_by_name'] ?? '—').toString())),
                      DataCell(Text(_date(spec.endsAt))),
                    ]);
                  }).toList(),
                ),
              ),
          ]);
        },
      );
}
