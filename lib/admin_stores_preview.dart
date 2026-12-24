import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_restaurant_panel_access.dart';
import 'business_hours.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_restaurant_ui.dart';
import 'core/supabase_client.dart';

// La vista del local como la ve el cliente.

String _merchantStatusLabel(Map<String, dynamic> row, String channel) {
  final visible =
      row[channel == 'preview' ? 'preview_visible' : 'production_visible'] == true;
  return row['active'] != true ? 'Inactivo'
      : visible ? 'Activo' : 'Pendiente de publicar';
}

List<Widget> _merchantChips(Map<String, dynamic> row, String channel) {
  final status = _merchantStatusLabel(row, channel);
  final mode = switch (row['courier_mode']?.toString()) {
    'courier' => 'Solo repartidor',
    'both' => 'Menú + repartidor',
    'menu' => 'Solo menú',
    _ => '',
  };
  final eta = (row['eta_min_minutes'] != null && row['eta_max_minutes'] != null)
      ? '${row['eta_min_minutes']}–${row['eta_max_minutes']} min' : '';
  return [
    RestChip(status,
      tone: status == 'Activo' ? RestChipTone.green
          : status == 'Inactivo' ? RestChipTone.red : RestChipTone.amber),
    if (mode.isNotEmpty) RestChip(mode, tone: RestChipTone.blue),
    RestChip(channel == 'preview' ? 'Prueba' : 'Producción',
      tone: RestChipTone.amber),
    if (eta.isNotEmpty) RestChip(eta, tone: RestChipTone.glass, icon: Icons.timer_outlined),
  ];
}

String _merchantSubtitle(Map<String, dynamic> row) => [
  friendlyCategory((row['category_key'] ?? '').toString()),
  (row['address'] ?? '').toString(),
].where((e) => e.trim().isNotEmpty && e != '-').join(' · ');

/// Read-only view of the merchant, fetched with the signed-in administrator's
/// existing access rights. No merchant password, session swap or role elevation.
class AdminStorePreview extends StatefulWidget {
  final Map<String, dynamic> merchant;
  final String channel;
  final bool readOnly;
  const AdminStorePreview({
    super.key,
    required this.merchant, required this.channel, this.readOnly = false,
  });

  @override
  State<AdminStorePreview> createState() =>
      AdminStorePreviewState();
}

class AdminStorePreviewState extends State<AdminStorePreview> {
  late final Future<Map<String, dynamic>> details = () async {
    final data = await supabase.rpc('admin_marketplace_merchant_detail',
      params: {'p_merchant_id': widget.merchant['id']});
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: RestUi.bg,
    appBar: AppBar(
      title: const Text('Vista administrativa del local'),
      leading: IconButton(
        tooltip: 'Volver',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: details,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: snapshot.hasError
            ? const Text('No se pudo cargar el restaurante.')
            : const CircularProgressIndicator());
        }
        final raw = snapshot.data!;
        final merchant = raw['merchant'] is Map
          ? Map<String, dynamic>.from(raw['merchant'] as Map)
          : widget.merchant;
        final products = raw['products'] is List
          ? (raw['products'] as List).whereType<Map>()
            .map((p) => Map<String, dynamic>.from(p)).toList()
          : <Map<String, dynamic>>[];
        return MerchantLocalView(
          merchant: merchant,
          products: products,
          channel: widget.channel,
          onOpenPanel: widget.readOnly
              ? null
              : () => goToRestaurantPanel(context, merchant, channel: widget.channel),
          onOpenPortal: () => launchUrl(
            Uri.parse('https://expressviajes.online/restaurantes/'),
            mode: LaunchMode.externalApplication),
        );
      },
    ),
  );
}

/// Vista administrativa de solo lectura del local. Solo presentación.
class MerchantLocalView extends StatelessWidget {
  final Map<String, dynamic> merchant;
  final List<Map<String, dynamic>> products;
  final String channel;
  /// `null` en solo lectura.
  final VoidCallback? onOpenPanel;
  final VoidCallback onOpenPortal;

  const MerchantLocalView({
    super.key,
    required this.merchant, required this.products, required this.channel,
    required this.onOpenPanel, required this.onOpenPortal,
  });

  @override
  Widget build(BuildContext context) {
    final featured = products.where((p) => p['is_featured'] == true).length;
    final rating = double.tryParse('${merchant['rating'] ?? ''}');
    final hours = parseBusinessHours(merchant['business_hours']);
    final hasHours = !businessHoursEmpty(merchant['business_hours']);
    final kpis = [
      RestKpi(label: 'Productos', value: '${products.length}',
        icon: Icons.restaurant_menu_outlined),
      RestKpi(label: 'Destacados', value: '$featured',
        icon: Icons.star_border_rounded),
      if (rating != null)
        RestKpi(label: 'Calificación', value: rating.toStringAsFixed(1),
          icon: Icons.star_rounded),
    ];
    final productsCard = RestCard(
      title: 'Productos del local',
      icon: Icons.lunch_dining_outlined,
      margin: EdgeInsets.zero,
      child: products.isEmpty
        ? const Text('Este negocio no tiene productos registrados.',
            style: TextStyle(color: RestUi.muted))
        : Column(children: [
            for (var i = 0; i < products.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(border: i == 0 ? null
                  : const Border(top: BorderSide(color: Color(0xFFF1F5F9)))),
                child: Row(children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(color: RestUi.soft,
                      borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.lunch_dining_outlined,
                      size: 20, color: RestUi.navy)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(
                    products[i]['name']?.toString() ?? 'Producto',
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(adminMoney(products[i]['price'],
                        products[i]['currency_code']?.toString()),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (products[i]['is_featured'] == true)
                      const Text('★ Destacado', style: TextStyle(
                        fontSize: 11, color: Color(0xFFB45309))),
                  ]),
                ]),
              ),
          ]),
    );
    final side = <Widget>[
      if (hasHours) RestCard(
        title: 'Horario',
        icon: Icons.schedule_outlined,
        child: Column(children: [
          for (final day in businessHourDayKeys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 90, child: Text(businessHourDayNames[day]!,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
                Expanded(child: hours[day]!.isEmpty
                  ? const Text('Cerrado', style: TextStyle(color: RestUi.muted))
                  : Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final r in hours[day]!)
                        RestChip('${r.from}–${r.to}', tone: RestChipTone.blue),
                    ])),
              ]),
            ),
        ]),
      ),
      RestCard(
        title: 'Solo lectura',
        icon: Icons.lock_outline_rounded,
        margin: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Esta es una vista administrativa. Para gestionar pedidos '
            'y productos, el propietario debe acceder con su propia cuenta al '
            'portal de restaurantes.',
            style: TextStyle(fontSize: 12, color: Color(0xFF475569))),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Abrir portal de propietarios'),
            onPressed: onOpenPortal,
          ),
        ]),
      ),
    ];
    return LayoutBuilder(builder: (context, bounds) {
      final width = bounds.maxWidth;
      final wide = width >= 900;
      return ListView(
        padding: EdgeInsets.all(width < 600 ? 12 : 20),
        children: [
          RestHero(
            name: merchant['name']?.toString() ?? 'Restaurante',
            subtitle: _merchantSubtitle(merchant),
            logoUrl: merchant['image_url']?.toString(),
            chips: _merchantChips(merchant, channel),
            actions: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white, foregroundColor: RestUi.navy),
                onPressed: onOpenPanel,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Ir al panel del restaurante')),
            ],
          ),
          const SizedBox(height: 14),
          RestResponsiveRow(breakpoint: 520, children: kpis),
          const SizedBox(height: 14),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 3, child: productsCard),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: Column(children: side)),
            ])
          else ...[
            productsCard,
            const SizedBox(height: 14),
            ...side,
          ],
        ],
      );
    });
  }
}
