import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart' show MoneyRpc, moneyError, moneyNum, moneyRpc;
import 'admin_people_board.dart';
import 'admin_services_model.dart';
import 'core/admin_ui.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

const String _advisorPanelUrl = 'https://expressviajes.online/asesor';
const String _photoBucket = 'sales-advisor-photos';

/// Asesores de ventas: alta de asesores, conteo por día, revisión de fotos
/// y pagos por registro terminado.
class AdminSalesAdvisorsPage extends StatefulWidget {
  const AdminSalesAdvisorsPage({super.key, required this.canEdit, this.rpc});

  final bool canEdit;
  final MoneyRpc? rpc;

  @override
  State<AdminSalesAdvisorsPage> createState() => _AdminSalesAdvisorsPageState();
}

class _AdminSalesAdvisorsPageState extends State<AdminSalesAdvisorsPage> {
  static const _publicBase = 'https://expressviajes.online';

  /// Foto del asesor: se elige de la galería y se guarda en un bucket privado.
  Future<void> _uploadPhoto(Map<String, dynamic> advisor) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final id = advisor['id'].toString();
    await _run(() async {
      final bytes = await picked.readAsBytes();
      final path = '$id/photo.jpg';
      await supabase.storage.from(_photoBucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
          );
      await supabase.rpc('admin_sales_set_advisor_photo', params: {
        'p_id': id,
        'p_path': path,
      });
    }, 'Foto del asesor guardada.');
  }

  /// Genera la credencial (6 × 8,7 cm): frente con foto y cargo; reverso con QR y código.
  Future<void> _printCredential(Map<String, dynamic> advisor) async {
    try {
      final value = await supabase.rpc(
        'admin_sales_advisor_credential',
        params: {'p_id': advisor['id']},
      );
      final data = Map<String, dynamic>.from(value as Map);
      final photoPath = data['photo_path']?.toString();
      if (photoPath == null || photoPath.isEmpty) {
        _say('Primero sube la foto del asesor (botón de cámara).');
        return;
      }
      final photo = await supabase.storage.from(_photoBucket).download(photoPath);
      final pdfBytes = await _buildCredentialPdf(
        name: data['name'].toString(),
        code: data['code'].toString(),
        photo: photo,
      );
      await Printing.layoutPdf(
        name: 'Credencial ${data['code']}',
        onLayout: (_) async => pdfBytes,
      );
    } catch (error) {
      _say(friendlyError(error));
    }
  }

  Future<Uint8List> _buildCredentialPdf({
    required String name,
    required String code,
    required Uint8List photo,
  }) async {
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/PlusJakartaSans-ExtraBold.ttf'),
    );
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'),
    );
    final logo = pw.MemoryImage(
      (await rootBundle.load('assets/branding/express_icon.png'))
          .buffer
          .asUint8List(),
    );
    const mm = PdfPageFormat.mm;
    final format = PdfPageFormat(60 * mm, 87 * mm, marginAll: 0);
    const navy = PdfColor.fromInt(0xFF0B1739);
    const blue = PdfColor.fromInt(0xFF0B57D0);
    final link = '$_publicBase/r/$code';

    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: format,
      build: (context) => pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            height: 20 * mm,
            color: navy,
            alignment: pw.Alignment.center,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Image(logo, height: 10 * mm),
                pw.SizedBox(width: 2 * mm),
                pw.Text(
                  'Express',
                  style: pw.TextStyle(font: bold, color: PdfColors.white, fontSize: 14),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 6 * mm),
          pw.Container(
            width: 36 * mm,
            height: 42 * mm,
            decoration: pw.BoxDecoration(border: pw.Border.all(color: blue, width: 0.6)),
            child: pw.Image(pw.MemoryImage(photo), fit: pw.BoxFit.cover),
          ),
          pw.SizedBox(height: 5 * mm),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4 * mm),
            child: pw.Text(
              name.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: bold, fontSize: 11, color: navy),
            ),
          ),
          pw.SizedBox(height: 3 * mm),
          pw.Container(
            color: blue,
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 2.5 * mm),
            alignment: pw.Alignment.center,
            child: pw.Text(
              'ASESOR DE VENTAS',
              style: pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.white),
            ),
          ),
        ],
      ),
    ));
    doc.addPage(pw.Page(
      pageFormat: format,
      build: (context) => pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            'ESCANEA EL QR',
            style: pw.TextStyle(font: bold, fontSize: 11, color: navy),
          ),
          pw.SizedBox(height: 4 * mm),
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: link,
            width: 40 * mm,
            height: 40 * mm,
          ),
          pw.SizedBox(height: 4 * mm),
          pw.Text(code, style: pw.TextStyle(font: bold, fontSize: 16, color: navy)),
          pw.SizedBox(height: 2 * mm),
          pw.Text(
            'Descarga la app Express y regístrate con este código.',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: regular, fontSize: 8),
          ),
          pw.Spacer(),
          pw.Container(height: 4 * mm, width: double.infinity, color: blue),
        ],
      ),
    ));
    return doc.save();
  }

  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final value = await (widget.rpc ?? moneyRpc)('admin_sales_overview', const {});
    return Map<String, dynamic>.from(value as Map);
  }

  void _reload() => setState(() => _future = _load());

  List<Map<String, dynamic>> _rows(dynamic value) => value is List
      ? value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList()
      : const [];

  String _money(dynamic amount) {
    final value = num.tryParse(amount?.toString() ?? '') ?? 0;
    return 'Bs ${value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)}';
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _say(done);
      _reload();
    } catch (error) {
      _say(friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Código automático: primer nombre + 3 caracteres al azar (ej. ANA-7K3).
  /// Sin 0/O ni 1/I para que no se confundan al leerlo.
  static String _generateCode(String fullName) {
    const accents = {
      'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U', 'Ñ': 'N',
    };
    final first = fullName.trim().toUpperCase().split(RegExp(r'\s+')).first;
    final letters = first
        .split('')
        .map((c) => accents[c] ?? c)
        .where((c) => RegExp('[A-Z]').hasMatch(c))
        .take(8)
        .join();
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    final suffix = List.generate(
      3,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    return '${letters.isEmpty ? 'ASESOR' : letters}-$suffix';
  }

  String _latestAccountQuery = '';

  /// Cuentas Express que coinciden con lo escrito (espera a que dejes de escribir).
  Future<List<Map<String, dynamic>>> _findAccounts(String query) async {
    final text = query.trim();
    _latestAccountQuery = text;
    if (text.length < 3) return const [];
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (text != _latestAccountQuery) return const [];
    try {
      final value = await supabase
          .rpc('admin_sales_find_accounts', params: {'p_query': text});
      return _rows(value);
    } catch (_) {
      return const [];
    }
  }

  Widget _emailField(
    TextEditingController controller,
    String helper,
    StateSetter setDialogState,
  ) {
    final focus = FocusNode();
    return RawAutocomplete<Map<String, dynamic>>(
      textEditingController: controller,
      focusNode: focus,
      displayStringForOption: (option) => option['email'].toString(),
      optionsBuilder: (value) => _findAccounts(value.text),
      onSelected: (_) => setDialogState(() {}),
      fieldViewBuilder: (context, textController, focusNode, onSubmit) =>
          TextField(
        controller: textController,
        focusNode: focusNode,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: 'Correo de su cuenta Express',
          helperText: helper,
          suffixIcon: const Icon(Icons.search_rounded, size: 18),
        ),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260, maxWidth: 420),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final option in options)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      option['already_advisor'] == true
                          ? Icons.badge_rounded
                          : Icons.person_outline_rounded,
                      size: 20,
                    ),
                    title: Text(option['email'].toString()),
                    subtitle: Text(
                      [
                        if (option['name'].toString().isNotEmpty)
                          option['name'].toString(),
                        if (option['already_advisor'] == true)
                          'Ya es asesor',
                      ].join(' · '),
                    ),
                    onTap: () => onSelected(option),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editAdvisor([Map<String, dynamic>? advisor]) async {
    final name = TextEditingController(text: advisor?['name']?.toString() ?? '');
    final code = TextEditingController(text: advisor?['code']?.toString() ?? '');
    final email = TextEditingController();
    var active = advisor?['active'] != false;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(advisor == null ? 'Nuevo asesor' : 'Editar asesor')),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nombre completo'),
                ),
                const SizedBox(height: 10),
                if (advisor == null)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'El código del QR se crea automáticamente al guardar.',
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                    ),
                  )
                else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Código del QR: ${advisor['code']} (no cambia)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: 10),
                _emailField(
                  email,
                  advisor == null
                      ? 'Escribe 3 letras y elige la cuenta de la lista.'
                      : 'Déjalo vacío para no cambiar la cuenta.',
                  setDialogState,
                ),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: active,
                  onChanged: (value) => setDialogState(() => active = value),
                  title: const Text('Activo'),
                ),
              ],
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
    final fullName = name.text.trim();
    final existingCode = code.text.trim().toUpperCase();
    final emailText = email.text.trim();
    if (save != true) return;
    if (fullName.length < 2) {
      _say('Escribe el nombre del asesor.');
      return;
    }
    var savedCode = existingCode;
    await _run(
      () async {
        // Si el código al azar ya existe, se intenta con otro.
        for (var attempt = 0; ; attempt++) {
          savedCode = advisor == null ? _generateCode(fullName) : existingCode;
          try {
            await supabase.rpc('admin_sales_advisor_save', params: {
              'p_id': advisor?['id'],
              'p_full_name': fullName,
              'p_code': savedCode,
              'p_email': emailText,
              'p_active': active,
            });
            return;
          } catch (error) {
            final duplicated = error.toString().contains('23505') &&
                error.toString().contains('code');
            if (advisor != null || !duplicated || attempt >= 4) rethrow;
          }
        }
      },
      advisor == null ? 'Asesor creado.' : 'Asesor guardado.',
    );
  }

  Future<void> _reviewEvidence(Map<String, dynamic> row) async {
    String? url;
    try {
      url = await supabase.storage
          .from('sales-evidence')
          .createSignedUrl(row['storage_path'].toString(), 300);
    } catch (error) {
      _say(friendlyError(error));
      return;
    }
    if (!mounted) return;
    final note = TextEditingController();
    final approve = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(
          'Foto de ${row['first_name'] ?? 'registro'} · ${row['role'] == 'driver' ? 'Conductor' : 'Pasajero'}',
        )),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Asesor: ${row['advisor']}'),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: Image.network(
                  url!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      const Text('No se pudo cargar la foto.'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Nota (opcional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Rechazar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Aprobar'),
          ),
        ],
      ),
    );
    final noteText = note.text.trim();
    if (approve == null) return;
    await _run(
      () async => supabase.rpc('admin_sales_review_evidence', params: {
        'p_evidence_id': row['evidence_id'],
        'p_approve': approve,
        'p_note': noteText,
      }),
      approve ? 'Foto aprobada: el pago quedó por pagar.' : 'Foto rechazada.',
    );
  }

  Future<void> _markPaid(Map<String, dynamic> row) async {
    final reference = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text('Pagar ${_money(row['amount'])} a ${row['advisor']}')),
        content: TextField(
          controller: reference,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Referencia de la transferencia',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Marcar pagado'),
          ),
        ],
      ),
    );
    final text = reference.text.trim();
    if (ok != true) return;
    await _run(
      () async => supabase.rpc('admin_sales_mark_paid', params: {
        'p_payout_id': row['payout_id'],
        'p_reference': text,
      }),
      'Pago registrado.',
    );
  }

  List<PeopleAction> _advisorActions(Map<String, dynamic> a) => [
        if (widget.canEdit) ...[
          PeopleAction(Icons.edit_outlined, 'Editar', () => _editAdvisor(a)),
          PeopleAction(Icons.photo_camera_outlined, 'Subir foto', () => _uploadPhoto(a)),
        ],
        PeopleAction(Icons.link_rounded, 'Copiar su enlace', () async {
          await Clipboard.setData(ClipboardData(text: '$_publicBase/r/${a['code']}'));
          _say('Enlace copiado: $_publicBase/r/${a['code']}');
        }),
        PeopleAction(Icons.badge_outlined, 'Credencial con QR', () => _printCredential(a)),
        PeopleAction(Icons.open_in_new_rounded, 'Abrir su página',
            () => launchUrl(Uri.parse(_advisorPanelUrl), mode: LaunchMode.externalApplication)),
      ];

  /// «2026-12-23» se muestra «23/12».
  static String _day(Object? value) {
    final d = DateTime.tryParse('$value');
    return d == null ? '$value' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }

  static String _role(Object? role) => role == 'driver' ? 'Conductor' : 'Pasajero';

  /// Fotos por revisar, registros marcados y pagos pendientes, en una sola tarjeta.
  List<Widget> _pending(List<Map<String, dynamic>> evidence, List<Map<String, dynamic>> flagged, List<Map<String, dynamic>> payouts) {
    final count = evidence.length + flagged.length + payouts.length;
    var i = 0;
    Widget? button(String label, VoidCallback onPressed, {bool filled = false}) {
      if (!widget.canEdit) return null;
      final action = _busy ? null : onPressed;
      return filled
          ? AdminSmallButtons(child: FilledButton(onPressed: action, child: Text(label)))
          : AdminSmallButtons(child: OutlinedButton(onPressed: action, child: Text(label)));
    }

    // El botón va como «value» para que en el teléfono también quede a la derecha.
    Widget row(IconData icon, String title, String subtitle, Widget? action) =>
        AdminRow(icon: icon, title: title, subtitle: subtitle, value: action, last: ++i == count);

    return [
      for (final e in evidence)
        row(Icons.photo_camera_rounded, 'Foto de ${e['first_name'] ?? 'registro'}',
            '${_role(e['role'])} · lo trajo ${e['advisor']}', button('Revisar', () => _reviewEvidence(e), filled: true)),
      for (final f in flagged)
        row(Icons.report_gmailerrorred_rounded, '${f['first_name'] ?? 'Registro'} · ${f['reason'] ?? 'En revisión'}',
            'Lo trajo ${f['advisor']}', button('Aceptar igual', () => _run(
                  () async => supabase.rpc('admin_sales_clear_flag', params: {'p_attribution_id': f['attribution_id']}),
                  'Registro liberado.',
                ))),
      for (final p in payouts)
        row(Icons.payments_rounded, 'Pagar ${_money(p['amount'])} a ${p['advisor']}',
            'Trajo un ${_role(p['role']).toLowerCase()}', button('Marcar pagado', () => _markPaid(p))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return AdminModulePage(children: [moneyError(friendlyError(snapshot.error), _reload)]);
        }
        final data = snapshot.data ?? const {};
        final advisors = _rows(data['advisors']);
        final byDay = _rows(data['by_day']);
        final flagged = _rows(data['flagged']);
        final evidence = _rows(data['evidence_pending']);
        final payouts = _rows(data['payouts_to_pay']);
        num sum(String key) => advisors.fold<num>(0, (total, a) => total + moneyNum(a[key]));
        final pending = _pending(evidence, flagged, payouts);

        return AdminModulePage(
          onRefresh: () async => _reload(),
          summary: 'Ganan por cada pasajero o conductor que completa su registro',
          actions: [
            IconButton(tooltip: 'Actualizar', onPressed: _reload, icon: const Icon(Icons.refresh_rounded)),
            if (widget.canEdit)
              FilledButton.icon(
                onPressed: _busy ? null : () => _editAdvisor(),
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Nuevo asesor'),
              ),
          ],
          children: [
            AdminFigures([
              ('Registrados', '${sum('attributed')}', null),
              ('Completados', '${sum('registered')}', svGreen),
              ('Por revisar', '${evidence.length + flagged.length}', svAmber),
              ('Por pagar', _money(sum('to_pay')), null),
            ]),
            AdminCard(title: 'Por atender', children: [
              const Divider(height: 1),
              if (pending.isEmpty) const PeopleEmpty('Nada pendiente.', icon: Icons.task_alt_rounded) else ...pending,
            ]),
            AdminCard(
              title: 'Equipo',
              subtitle: 'Pasajero: Bs 1 · Conductor aprobado: Bs 2. Se paga solo con registro terminado y foto aprobada.',
              children: [
                const Divider(height: 1),
                if (advisors.isEmpty) const PeopleEmpty('Todavía no hay asesores.'),
                for (final (i, a) in advisors.indexed)
                  AdminRow(
                    leading: CircleAvatar(
                      radius: 19,
                      backgroundColor: adminUiBlueSoft,
                      child: Text(personInitials('${a['name']}'),
                          style: const TextStyle(color: adminUiBlue, fontSize: 13, fontWeight: FontWeight.w800)),
                    ),
                    title: '${a['name']} · ${a['code']}'
                        '${a['active'] == true ? '' : ' · Inactivo'}'
                        '${a['has_account'] == true ? '' : ' · Sin cuenta'}',
                    subtitle: 'Hoy: ${a['today']} · ${a['attributed']} registrados · ${a['registered']} completos · '
                        'por pagar ${_money(a['to_pay'])} · pagado ${_money(a['paid'])}',
                    actions: _advisorActions(a),
                    last: i == advisors.length - 1,
                  ),
                const SizedBox(height: 8),
                Text('Cada asesor ve su QR y sus registros en ${_publicBase.replaceFirst('https://', '')}/asesor',
                    style: const TextStyle(color: svGray, fontSize: 12)),
              ],
            ),
            AdminCard(title: 'Registros por día (últimos 30 días)', children: [
              const Divider(height: 1),
              if (byDay.isEmpty) const Text('Todavía no hay registros.', style: TextStyle(color: svGray)),
              for (final (i, d) in byDay.indexed)
                AdminRow(
                  title: '${_day(d['day'])} · ${d['advisor']}',
                  subtitle: 'Registrados ${d['attributed']} · Completados ${d['registered']}',
                  last: i == byDay.length - 1,
                ),
            ]),
          ],
        );
      },
    );
  }
}
