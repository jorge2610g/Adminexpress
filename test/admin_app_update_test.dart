import 'dart:async';

import 'package:adminexpress/admin_app_update.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> latest(int build) => {
      'build': build,
      'version': '1.2.0',
      'path': 'x.apk',
      'sha256': 'a' * 64,
      'size_bytes': 23068672,
      'notes': 'Mejoras en Pedidos y viajes.',
    };

void main() {
  test('solo ofrece una versión más nueva que la instalada', () async {
    Future<bool> offers(int installed, Object? value) async {
      final u = AdminUpdater(supported: true, installedBuild: () async => installed, fetchLatest: () async => value);
      await u.check();
      return u.available != null;
    }

    expect(await offers(50, latest(51)), isTrue);
    expect(await offers(51, latest(51)), isFalse);
    expect(await offers(52, latest(51)), isFalse);
    expect(await offers(50, null), isFalse);
    expect(await offers(0, latest(51)), isFalse);
  });

  testWidgets('avisa sola una vez, descarga con avance y abre el instalador', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final done = Completer<String>();
    late void Function(double) report;
    String? installed;
    final u = AdminUpdater(
      supported: true,
      installedBuild: () async => 50,
      fetchLatest: () async => latest(51),
      download: (_, onProgress) {
        report = onProgress;
        return done.future;
      },
      install: (path) async => installed = path,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Column(children: [AdminUpdateBanner(updater: u), AdminUpdateMenuTile(updater: u)])),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Actualización disponible'), findsOneWidget);
    expect(find.text('Express Admin 1.2.0 · 22 MB'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Actualizar'));
    await tester.pump();
    report(.42);
    await tester.pump();
    expect(find.text('Descargando… 42 %'), findsOneWidget);
    done.complete('/tmp/x.apk');
    await tester.pumpAndSettle();
    expect(installed, '/tmp/x.apk');
    await tester.tap(find.text('Más tarde'));
    await tester.pumpAndSettle();
    expect(find.text('Hay una actualización disponible: 1.2.0'), findsOneWidget);
    expect(find.text('Actualizar a 1.2.0'), findsOneWidget);
    // Al volver a la app no insiste con la misma versión.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Actualización disponible'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('si falla la descarga lo dice y deja reintentar', (tester) async {
    final u = AdminUpdater(
      supported: true,
      installedBuild: () async => 50,
      fetchLatest: () async => latest(51),
      download: (_, __) async => throw Exception('red'),
      install: (_) async {},
    );
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AdminUpdateBanner(updater: u))));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Actualizar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo descargar'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('en la web no aparece nada', (tester) async {
    final u = AdminUpdater(supported: false, installedBuild: () async => 1, fetchLatest: () async => latest(51));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Column(children: [AdminUpdateBanner(updater: u), AdminUpdateMenuTile(updater: u)])),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });
}
