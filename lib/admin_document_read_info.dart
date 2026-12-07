import 'package:flutter/material.dart';

/// Datos leídos del carné o la licencia, para la ficha del conductor.
/// Todo es de solo lectura; las fechas llegan como AAAA-MM-DD (sin hora).

/// Fecha AAAA-MM-DD (o con hora) como día sin zona horaria, o null.
DateTime? parseDateOnly(Object? raw) {
  final text = raw?.toString().trim() ?? '';
  if (text.length < 10) return null;
  final parsed = DateTime.tryParse(text.substring(0, 10));
  if (parsed == null) return null;
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}

/// Vencimiento guardado con hora (UTC). La app lo guarda como la medianoche que TERMINA el último día de
/// vigencia (el día siguiente a las 00:00 del país: 03:00-05:00 UTC), así que el último día es el anterior.
DateTime? parseStoredExpiry(Object? raw) {
  final parsed = DateTime.tryParse(raw?.toString() ?? '');
  if (parsed == null) return null;
  final utc = parsed.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day).subtract(const Duration(days: 1));
}

String formatDay(DateTime? day) {
  if (day == null) return '—';
  final d = day.day.toString().padLeft(2, '0');
  final m = day.month.toString().padLeft(2, '0');
  return '$d/$m/${day.year}';
}

class DocumentExpiryNotice {
  final String text;
  final bool expired;
  final bool soon;
  const DocumentExpiryNotice(this.text, {this.expired = false, this.soon = false});
}

/// «Vencido» / «Vence hoy» / «Vence en N días». `soon` = 30 días o menos.
DocumentExpiryNotice? documentExpiryNotice(DateTime? expiry, DateTime now) {
  if (expiry == null) return null;
  final today = DateTime.utc(now.year, now.month, now.day);
  final days = DateTime.utc(expiry.year, expiry.month, expiry.day).difference(today).inDays;
  if (days < 0) return const DocumentExpiryNotice('Vencido', expired: true);
  if (days == 0) return const DocumentExpiryNotice('Vence hoy', soon: true);
  if (days == 1) return const DocumentExpiryNotice('Vence en 1 día', soon: true);
  return DocumentExpiryNotice('Vence en $days días', soon: days <= 30);
}

/// Número leído por tipo de documento (el de la licencia sirve para «Número de licencia»).
String? readLicenseNumber(List<Map<String, dynamic>> reads) {
  for (final read in reads) {
    if (read['kind'] == 'driver_license') {
      final number = read['read_number']?.toString().trim() ?? '';
      if (number.isNotEmpty) return number;
    }
  }
  return null;
}

/// Lo leído de un documento, por su id.
Map<String, dynamic>? readForDocument(List<Map<String, dynamic>> reads, Object? documentId) {
  final id = documentId?.toString() ?? '';
  if (id.isEmpty) return null;
  for (final read in reads) {
    if (read['document_id']?.toString() == id) return read;
  }
  return null;
}

class AdminDocumentReadInfo extends StatelessWidget {
  final Map<String, dynamic> document;
  final Map<String, dynamic>? read;
  final DateTime? now;

  const AdminDocumentReadInfo({super.key, required this.document, this.read, this.now});

  static const _muted = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    final typedNumber = document['document_number']?.toString().trim() ?? '';
    final readNumber = read?['read_number']?.toString().trim() ?? '';
    final number = readNumber.isNotEmpty ? readNumber : typedNumber;
    final birth = parseDateOnly(read?['birth_date']);
    final issue = parseDateOnly(read?['issue_date']);
    final expiry = parseDateOnly(read?['expiry_date']) ?? parseStoredExpiry(document['expires_at']);
    final notice = documentExpiryNotice(expiry, now ?? DateTime.now());
    const style = TextStyle(color: _muted, fontSize: 11);

    final lines = <Widget>[
      if (number.isNotEmpty) Text('Número: $number', style: style),
      if (birth != null) Text('Nacimiento: ${formatDay(birth)}', style: style),
      if (issue != null) Text('Emisión: ${formatDay(issue)}', style: style),
      if (expiry != null)
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Vencimiento: ${formatDay(expiry)}', style: style),
            if (notice != null) _NoticeChip(notice),
          ],
        ),
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines);
  }
}

class _NoticeChip extends StatelessWidget {
  final DocumentExpiryNotice notice;
  const _NoticeChip(this.notice);

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = notice.expired
        ? (const Color(0xFFFDECEA), const Color(0xFFB42318))
        : notice.soon
            ? (const Color(0xFFFFF4E5), const Color(0xFFB54708))
            : (const Color(0xFFE7F6EC), const Color(0xFF067647));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(notice.text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
