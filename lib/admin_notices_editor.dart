import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'admin_comm_support_avisos.dart' show AdminCommRpc;
import 'admin_module_ui.dart';
import 'admin_notification_schedules.dart' show AdminNotificationScheduleRpc;
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

void adminNoticeToast(BuildContext context, Object message) => ScaffoldMessenger.of(context)
    .showSnackBar(SnackBar(content: Text(message is String ? message : friendlyError(message))));

typedef NoticeRpc = Future<dynamic> Function(String name, Map<String, dynamic> params);

/// Antes de avisar al teléfono: a cuántos les llega.
Future<bool> confirmNoticePush(BuildContext context,
    {required String channel,
    required String text,
    required Object? audience,
    required String? zoneId,
    required Object? partnerId,
    NoticeRpc? rpc}) async {
  final params = {'p_channel': channel, 'p_audience': audience, 'p_zone_id': zoneId, 'p_partner_id': partnerId};
  Map? count;
  while (count == null) {
    try {
      final value = rpc != null
          ? await rpc(AdminNotificationScheduleRpc.estimate, params)
          : await supabase.rpc(AdminNotificationScheduleRpc.estimate, params: params);
      if (value is Map && value['recipients'] is num) count = value;
    } catch (_) {}
    if (!context.mounted) return false;
    if (count == null &&
        !await adminConfirm(context,
            title: 'No se pudo contar a los destinatarios',
            text: 'Sin saber a cuántos les llega no se envía.',
            action: 'Reintentar')) {
      return false;
    }
    if (!context.mounted) return false;
  }
  return adminConfirm(
    context,
    title: channel == 'preview' ? 'Enviar push · Prueba' : 'Enviar push · Producción',
    text: '$text\n\n'
        'Destinatarios: ${count['recipients']}\n'
        'Con push activo: ${count['push_enabled'] ?? '—'}\n'
        'Android: ${count['native_enabled'] ?? '—'} · Web: ${count['web_enabled'] ?? '—'}',
    action: 'Enviar',
  );
}

/// Aviso que queda guardado en la app: categoría, imagen, botones y cuánto dura.
class AdminAvisoDialog extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final String? zoneName;
  final List<Map<String, dynamic>> partners;
  final Map<String, dynamic>? aviso;

  const AdminAvisoDialog({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.zoneName,
    required this.partners,
    required this.aviso,
    this.draft,
  });

  /// Lo ya escrito en «Enviar»: con eso se abre un aviso nuevo.
  final Map<String, dynamic>? draft;

  @override
  State<AdminAvisoDialog> createState() => AdminAvisoDialogState();
}

class AdminAvisoDialogState extends State<AdminAvisoDialog> {
  late final TextEditingController title;
  late final TextEditingController body;
  String imageUrl = '';
  final List<(TextEditingController, TextEditingController)> buttons = [];
  Uint8List? pickedBytes;
  String pickedName = '';
  late final TextEditingController days;
  late String category;
  late String audience;
  String? partnerId;
  late bool sendPush;
  bool saving = false;

  bool get editing => widget.aviso != null;

  @override
  void initState() {
    super.initState();
    final a = widget.aviso ?? widget.draft;
    title = TextEditingController(text: a?['title']?.toString() ?? '');
    body = TextEditingController(text: a?['body']?.toString() ?? '');
    imageUrl = a?['image_url']?.toString() ?? '';
    category = a?['category']?.toString() ?? 'aviso';
    audience = a?['audience']?.toString() ?? 'drivers';
    partnerId = a?['partner_id']?.toString();
    // Por defecto: borrado a los 30 días. Al editar se calculan los días que faltan.
    String initialDays = '30';
    if (widget.aviso != null) {
      final expires = DateTime.tryParse(a!['expires_at']?.toString() ?? '');
      initialDays = expires == null
          ? '0'
          : expires.difference(DateTime.now()).inDays.clamp(1, 3650).toString();
    }
    final saved = a?['buttons'];
    if (saved is List) {
      for (final b in saved.whereType<Map>()) {
        buttons.add((
          TextEditingController(text: b['label']?.toString() ?? ''),
          TextEditingController(text: b['url']?.toString() ?? ''),
        ));
      }
    }
    days = TextEditingController(text: initialDays);
    sendPush = !editing;
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    days.dispose();
    for (final b in buttons) {
      b.$1.dispose();
      b.$2.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 86,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      if (mounted) adminNoticeToast(context, 'La imagen debe pesar menos de 5 MB.');
      return;
    }
    setState(() {
      pickedBytes = bytes;
      pickedName = file.name;
    });
  }

  Future<String> _uploadImage() async {
    final name = pickedName.toLowerCase();
    final ext = name.endsWith('.png')
        ? 'png'
        : name.endsWith('.webp')
            ? 'webp'
            : 'jpg';
    final type = ext == 'png'
        ? 'image/png'
        : ext == 'webp'
            ? 'image/webp'
            : 'image/jpeg';
    final path = '${widget.channel}/${widget.zoneId ?? 'global'}/'
        '${DateTime.now().microsecondsSinceEpoch}.$ext';
    final bucket = supabase.storage.from('express-announcements');
    await bucket.uploadBinary(
      path,
      pickedBytes!,
      fileOptions: FileOptions(contentType: type, upsert: false),
    );
    return bucket.getPublicUrl(path);
  }

  Future<void> _save() async {
    if (saving) return;
    final t = title.text.trim();
    final b = body.text.trim();
    if (t.isEmpty || b.isEmpty) {
      adminNoticeToast(context, 'Escribe el título y el mensaje.');
      return;
    }
    final d = int.tryParse(days.text.trim()) ?? 30;
    final expires = d <= 0
        ? null
        : DateTime.now().toUtc().add(Duration(days: d)).toIso8601String();
    setState(() => saving = true);
    if (sendPush && widget.aviso?['with_push'] != true) {
      final ok = await confirmNoticePush(context,
          channel: widget.channel,
          text: 'Se publicará “$t” y se avisará al teléfono.',
          audience: audience,
          zoneId: widget.zoneId,
          partnerId: audience == 'passengers' ? null : partnerId);
      if (!mounted) return;
      if (!ok) return setState(() => saving = false);
    }
    try {
      if (pickedBytes != null) imageUrl = await _uploadImage();
      final result = await supabase.rpc(
        AdminCommRpc.announcementSave,
        params: {
          'p_channel': widget.channel,
          'p_id': widget.aviso?['id'],
          'p_category': category,
          'p_title': t,
          'p_body': b,
          'p_image_url': imageUrl.isEmpty ? null : imageUrl,
          'p_audience': audience,
          'p_zone_id': widget.zoneId,
          'p_partner_id': audience == 'passengers' ? null : partnerId,
          'p_publish_at': null,
          'p_expires_at': expires,
          'p_status': widget.aviso?['status'] ?? 'published',
          'p_buttons': [
            for (final b in buttons)
              if (b.$1.text.trim().isNotEmpty || b.$2.text.trim().isNotEmpty)
                {'label': b.$1.text.trim(), 'url': b.$2.text.trim()},
          ],
        },
      );
      final id = (result is Map ? result : const {})['id'];
      var pushError = '';
      if (sendPush && widget.aviso?['with_push'] != true && id != null) {
        try {
          await supabase.rpc(
            AdminCommRpc.sendPush,
            params: {
              'p_channel': widget.channel,
              'p_mode': 'with_announcement',
              'p_title': AdminCommRpc.pushTitleFrom(t),
              'p_body': AdminCommRpc.pushBodyFrom(b),
              'p_audience': audience,
              'p_zone_id': widget.zoneId,
              'p_partner_id': audience == 'passengers' ? null : partnerId,
              'p_announcement_id': id,
            },
          );
        } catch (e) {
          pushError = friendlyError(e);
        }
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      if (pushError.isNotEmpty) {
        adminNoticeToast(
          context,
          'Aviso guardado, pero la push no salió: $pushError',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        adminNoticeToast(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final zonePartners = widget.partners
        .where((p) =>
            widget.zoneId == null || p['zone_id']?.toString() == widget.zoneId)
        .toList();
    final alreadyPushed = widget.aviso?['with_push'] == true;
    return AlertDialog(
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(busy: saving, child: Text(editing ? 'Editar aviso' : 'Nuevo aviso')),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminFields([
              AdminDropdownField<String>(
                initialValue: category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  for (final e in AdminCommRpc.announcementCategories.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => category = v);
                },
              ),
              TextField(
                controller: title,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  hintText: 'Ej. Invitación a la fiesta de aniversario',
                ),
              ),
              ]),
              const SizedBox(height: 4),
              TextField(
                controller: body,
                minLines: 3,
                maxLines: 12,
                maxLength: 8000,
                decoration: const InputDecoration(
                  labelText: 'Mensaje',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 6),
              if (pickedBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(pickedBytes!,
                      height: 150, fit: BoxFit.cover),
                )
              else if (imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    imageUrl,
                    height: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Text('Imagen no disponible'),
                  ),
                ),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: saving ? null : _pickImage,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      pickedBytes != null || imageUrl.isNotEmpty
                          ? 'Cambiar imagen'
                          : 'Subir imagen desde la galería',
                    ),
                  ),
                  if (pickedBytes != null || imageUrl.isNotEmpty)
                    TextButton(
                      onPressed: saving
                          ? null
                          : () => setState(() {
                                pickedBytes = null;
                                pickedName = '';
                                imageUrl = '';
                              }),
                      child: const Text('Quitar'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Botones con enlace (opcional, máximo 3)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              for (var i = 0; i < buttons.length; i++)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: buttons[i].$1,
                        maxLength: 30,
                        decoration: const InputDecoration(
                          labelText: 'Texto',
                          hintText: 'Ver ubicación',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: buttons[i].$2,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Enlace https://',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar botón',
                      onPressed: () => setState(() {
                        final b = buttons.removeAt(i);
                        b.$1.dispose();
                        b.$2.dispose();
                      }),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              if (buttons.length < 3)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => buttons.add((
                          TextEditingController(),
                          TextEditingController(),
                        ))),
                    icon: const Icon(Icons.add_link_rounded),
                    label: const Text('Añadir botón'),
                  ),
                ),
              const SizedBox(height: 10),
              AdminFields([
              AdminDropdownField<String>(
                initialValue: audience,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Destinatarios'),
                items: [
                  for (final e in AdminCommRpc.audienceLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      audience = v;
                      if (v == 'passengers') partnerId = null;
                    });
                  }
                },
              ),
              TextField(
                controller: days,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Se borra solo a los (días)',
                  helperText: '0 = no caduca nunca. Por defecto 30 días.',
                ),
              ),
              ]),
              const SizedBox(height: 8),
              Text(
                'Zona: ${widget.zoneName ?? 'la zona seleccionada'}',
                style: const TextStyle(color: adminUiMuted, fontSize: 12),
              ),
              if (audience != 'passengers' && zonePartners.isNotEmpty) ...[
                const SizedBox(height: 10),
                AdminDropdownField<String?>(
                  initialValue: partnerId,
                  decoration: const InputDecoration(
                    labelText: 'Empresa / sindicato (opcional)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todas las organizaciones'),
                    ),
                    for (final p in zonePartners)
                      DropdownMenuItem<String?>(
                        value: p['id']?.toString(),
                        child: Text((p['name'] ?? 'Organización').toString()),
                      ),
                  ],
                  onChanged: (v) => setState(() => partnerId = v),
                ),
              ],
              const SizedBox(height: 6),
              if (alreadyPushed)
                const Text(
                  'Este aviso ya tiene su notificación push enviada.',
                  style: TextStyle(color: adminUiMuted, fontSize: 12),
                )
              else
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: sendPush,
                  onChanged: (v) => setState(() => sendPush = v ?? false),
                  title: const Text('Enviar también notificación push'),
                  subtitle: const Text(
                    'Al tocarla, la app abre este aviso.',
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: saving ? null : _save,
          child: saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(editing ? 'Guardar' : 'Publicar'),
        ),
      ],
    );
  }
}
