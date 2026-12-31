import 'package:adminexpress/admin_home_sections.dart';
import 'package:adminexpress/admin_order_accounts.dart';
import 'package:adminexpress/admin_store_access.dart';
import 'package:adminexpress/admin_stores_detail.dart';
import 'package:adminexpress/admin_stores_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _merchant = {'id': 'm', 'name': 'Local', 'category_key': 'restaurants', 'active': true};

void main() {
  testWidgets('con solo «Ver» la ficha no tiene botones de cambiar', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminStoreDetail(
          merchant: _merchant,
          channel: 'production',
          access: AdminStoreAccess.forOperator((p) => p == 'marketplace.view'),
          loader: () async => StoreDetailData({..._merchant}),
          onEnter: () {},
          onEdit: () {},
          onServices: () {},
          onAccess: () {},
          onBanner: () {},
          onPreview: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    for (final label in ['Editar local', 'Qué usa y tarifas', 'Correo y contraseña', 'Crear banner', 'Entrar a su panel']) {
      expect(find.text(label), findsNothing, reason: label);
    }
    expect(tester.widget<FilterChip>(find.byType(FilterChip)).onSelected, isNull);
  });

  testWidgets('sin permiso de cambiar la lista no ofrece «Nuevo local»', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminStoresList(
          channel: 'production',
          zoneId: null,
          merchants: const [],
          onRefresh: () async {},
          onNew: null,
          onOpen: (_) {},
          onEnter: null,
          onPreview: (_) {},
          onEdit: null,
          onServices: null,
          onAccess: null,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo local'), findsNothing);
  });

  testWidgets('las cuentas del pedido respetan «pedidos» y «dinero»', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminOrderAccountsDialog(
          order: const {'id': 'o'},
          detail: const {
            'order': {
              'id': 'o', 'status': 'preparing', 'payment_method': 'cash', 'payment_status': 'pending',
              'currency_code': 'USD', 'total_amount': 10, 'assigned_driver_id': 'd',
            },
            'financials': {'merchant_owes_driver': 2, 'collector': 'merchant'},
          },
          rpc: (_, __) async => null,
          canOrders: false,
          canMoney: false,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Listo · buscar repartidor'), findsNothing);
    expect(find.text('Confirmar pago al repartidor'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('el operador no toca las secciones del inicio que no son de Restaurante o Súper', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminHomeSections(
            channel: 'production',
            zoneId: 'z',
            merchants: const [],
            storesOnly: true,
            servicesLoader: () async => <String>{},
            rpc: (_, __) async => [
              {'id': 'a', 'kind': 'categories', 'service_key': 'restaurants', 'rule': 'all', 'title': 'Comida', 'active': true},
              {'id': 'b', 'kind': 'banners', 'service_key': null, 'rule': 'all', 'title': 'General', 'active': true},
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Editar Comida'), findsOneWidget);
    expect(find.byTooltip('Editar General'), findsNothing);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.arrow_downward_rounded)).onPressed, isNull);
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('Banner'), findsNothing);
  });
}
