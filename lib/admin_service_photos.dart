import 'package:flutter/material.dart';

import 'admin_driver_document_viewer.dart';
import 'admin_services_model.dart';
import 'core/supabase_client.dart';

/// Los archivos viven en un bucket privado: se ven con un enlace temporal.
Future<String> _shipmentPhotoUrl(String path) => supabase.storage.from('parcel-evidence').createSignedUrl(path, 600);

/// «Al recoger» y «Al entregar», una al lado de la otra, con su hora en la ciudad.
/// [photos] es lo que devuelve `admin_shipment_photos_v1` o `admin_order_photos_v1`.
class ServicePhotos extends StatelessWidget {
  final ServiceRow row;
  final Map<String, dynamic> photos;
  const ServicePhotos({super.key, required this.row, required this.photos});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _stage(context, 'pickup', 'Al recoger')),
        const SizedBox(width: 12),
        Expanded(child: _stage(context, 'delivery', 'Al entregar')),
      ]);

  Widget _stage(BuildContext context, String stage, String title) {
    final data = photos[stage] is Map ? photos[stage] as Map : const {};
    final path = svText(data['path']), reason = svText(data['skip_reason']);
    final at = serviceDate(data['at']);
    const height = 130.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 12, color: svGray)),
      const SizedBox(height: 5),
      if (path.isNotEmpty)
        LayoutBuilder(
          builder: (_, box) => AdminDocumentThumbnail(
            key: ValueKey('photo-$stage'),
            path: path,
            size: box.maxWidth,
            height: height,
            tooltip: 'Ver foto',
            resolver: _shipmentPhotoUrl,
            onTap: () => _open(context, path, '$title · ${serviceHasMerchant(row) ? 'Pedido' : 'Envío'} #${row['ref']}'),
          ),
        )
      else
        Container(
          height: height,
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: const Color(0xFFF2F4F7), borderRadius: BorderRadius.circular(10)),
          child: Text(servicePhotoMissing(row, stage, reason),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: svGray, fontWeight: FontWeight.w600)),
        ),
      if (at != null && (path.isNotEmpty || reason.isNotEmpty))
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(serviceClock(at), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: svInk)),
        ),
    ]);
  }

  Future<void> _open(BuildContext context, String path, String title) => showDialog<void>(
        context: context,
        barrierColor: Colors.black87,
        builder: (dialogContext) {
          final available = MediaQuery.sizeOf(dialogContext);
          return Dialog(
            insetPadding: const EdgeInsets.all(16),
            backgroundColor: const Color(0xFF111827),
            child: SizedBox(
              width: available.width - 32,
              height: available.height * .84,
              child: AdminDocumentViewer(
                path: path,
                title: title,
                resolver: _shipmentPhotoUrl,
                onClose: () => Navigator.pop(dialogContext),
              ),
            ),
          );
        },
      );
}
