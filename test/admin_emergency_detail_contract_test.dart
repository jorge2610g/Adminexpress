import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Contrato de la sección SOS del panel: detalle en dos columnas, resolución
/// con admin_resolve_emergency_v3 y aviso de alertas nuevas. Son comprobaciones
/// de fuente; la autorización real está en las RPC de Supabase.
void main() {
  late String panel;
  late String security;
  late String alertsView;
  late String dialog;
  late String pubspec;

  String between(String text, String start, String end) {
    final a = text.indexOf(start);
    final b = text.indexOf(end);
    expect(a, isNonNegative, reason: 'falta $start');
    expect(b, greaterThan(a), reason: 'falta $end después de $start');
    return text.substring(a, b);
  }

  late String module;
  late String emergencies;

  setUpAll(() {
    panel = File('lib/admin_panel.dart').readAsStringSync();
    pubspec = File('pubspec.yaml').readAsStringSync();
    module = File('lib/admin_alerts_module.dart').readAsStringSync();
    emergencies = File('lib/admin_alerts_emergencies.dart').readAsStringSync();
    security = between(panel, '  Widget _alerts(int value) {', '  void _openEmergencyDetail(');
    alertsView = module.substring(module.indexOf('class AdminAlertsFrame extends StatefulWidget'));
    dialog = emergencies.substring(emergencies.indexOf('Future<void> openEmergencyMap('));
  });

  group('lista de alertas', () {
    test('la sección usa la vista con refresco y no realtime', () {
      expect(security, contains('return AdminAlertsFrame('));
      expect(security, contains('revision: revision,'));
      expect(alertsView, contains('Duration(seconds: 10)'));
      expect(alertsView, contains('Timer.periodic(_pollEvery'));
      expect(alertsView, contains('_timer?.cancel();'));
      expect(alertsView, isNot(contains('onPostgresChanges')));
      expect(alertsView, isNot(contains('.stream(')));
    });

    test('el refresco se reinicia al cambiar la revisión del panel', () {
      expect(alertsView, contains('oldWidget.revision != widget.revision'));
    });

    test('la primera consulta fija la base y no suena por alertas antiguas', () {
      expect(alertsView, contains('final announce = _baselineReady && fresh.isNotEmpty;'));
    });

    test('una alerta nueva muestra banner con «Ver alerta» y suena', () {
      expect(alertsView, contains("'Ver alerta'"));
      expect(alertsView, contains('Nueva alerta SOS de'));
      expect(alertsView, contains('unawaited(_playAlert())'));
      expect(alertsView, contains("AssetSource(_alertAsset)"));
      expect(alertsView, contains("'sounds/alerta_sos.wav'"));
    });

    test('el sonido necesita un clic: botón «Activar sonido»', () {
      expect(alertsView, contains("'Activar sonido'"));
      expect(alertsView, contains('if (!_alertSoundUnlocked || _alertSoundMuted) return;'));
    });

    test('el audio y su archivo están declarados en el proyecto', () {
      expect(pubspec, contains('audioplayers:'));
      expect(pubspec, contains('- assets/sounds/alerta_sos.wav'));
      expect(
        File('assets/sounds/alerta_sos.wav').existsSync(),
        isTrue,
        reason: 'falta el asset de sonido',
      );
    });
  });

  group('detalle de la alerta', () {
    test('el módulo abre el detalle desde la tarjeta y desde el aviso', () {
      expect(security, contains('onOpen: _openEmergencyDetail,'));
      expect(security, contains('onOpenAlert: (row) => _openEmergencyDetail('));
      expect(dialog, contains('widget.onOpen(id)'));
    });

    test('llama admin_emergency_detail_v1 con p_emergency_id y p_channel', () {
      final load = between(panel, '  Future<Map<String, dynamic>> _emergencyDetail(', '  /// Abre el detalle de una alerta.');
      expect(load, contains("'admin_emergency_detail_v1'"));
      expect(load, contains("'p_emergency_id': emergencyId"));
      expect(load, contains("'p_channel': _sectionChannel(6)"));
    });

    test('pasajero a la izquierda y conductor a la derecha en pantalla ancha', () {
      expect(dialog, contains('final wide = screenWidth >= 900;'));
      final row = between(dialog, 'final people = wide', '\n        : Column(');
      expect(row.indexOf('passengerPanel'), lessThan(row.indexOf('driverPanel')));
      expect(row, contains('Row('));
    });

    test('en pantalla pequeña se apilan con el pasajero primero', () {
      final from = dialog.indexOf(
        ': Column(\n            crossAxisAlignment: CrossAxisAlignment.stretch,',
      );
      expect(from, isNonNegative, reason: 'falta la versión apilada');
      final stacked = dialog.substring(from, from + 220);
      expect(stacked.indexOf('passengerPanel'), lessThan(stacked.indexOf('driverPanel')));
    });

    test('muestra los datos pedidos de pasajero y conductor', () {
      for (final label in [
        "'Correo'",
        "'Zona'",
        "'Estado de cuenta'",
        "'Vehículo'",
        "'Placa'",
        "'Calificación'",
        "'Teléfono'",
      ]) {
        expect(dialog, contains(label));
      }
      expect(dialog, contains("'Copiar teléfono'"));
    });

    test('estados vacíos: sin conductor, sin viaje y sin ubicación', () {
      expect(dialog, contains("'Sin conductor asignado'"));
      expect(dialog, contains("'Sin viaje asociado'"));
      expect(dialog, contains("'Sin ubicación enviada'"));
      expect(dialog, contains("'Abrir en mapa'"));
      expect(dialog, contains("'https://www.google.com/maps?q=\$lat,\$lng'"));
    });

    test('error de la RPC con botón Reintentar', () {
      expect(dialog, contains("'Reintentar'"));
      expect(dialog, contains('No se pudo cargar el detalle de la alerta.'));
    });

    test('aviso cuando pasajero y conductor tienen el mismo teléfono', () {
      expect(dialog, contains('samePhone'));
      expect(
        dialog,
        contains('Mismo teléfono en ambas cuentas: revisa la cuenta de prueba.'),
      );
    });

    test('los teléfonos solo se copian al portapapeles, sin enviarlos', () {
      expect(dialog, contains('Clipboard.setData(ClipboardData(text: phone))'));
      expect(dialog, isNot(contains('http.post')));
      expect(dialog, isNot(contains('sendEmail')));
    });

    test('las emergencias importan url_launcher para abrir el mapa', () {
      expect(emergencies, contains("import 'package:url_launcher/url_launcher.dart';"));
      expect(dialog, contains('launchUrl(uri, mode: LaunchMode.externalApplication)'));
    });
  });

  group('resolver', () {
    test('usa admin_resolve_emergency_v3 y ya no la v2', () {
      expect(panel, contains("'admin_resolve_emergency_v3'"));
      expect(panel, isNot(contains("'admin_resolve_emergency_v2'")));
    });

    test('informa si el viaje se reanudó', () {
      expect(panel, contains("result['trip_resumed'] == true"));
      expect(panel, contains('Alerta resuelta. El viaje se reanudó.'));
      expect(
        panel,
        contains('El viaje sigue en emergencia porque hay otra alerta abierta.'),
      );
    });

    test('Resolver depende del permiso safety_sos.resolve', () {
      expect(security, contains("final canResolve = _can('safety_sos.resolve');"));
      expect(security, contains('canResolve: canResolve,'));
      expect(dialog, contains('if (widget.canResolve) ...['));
      expect(dialog, contains('if (widget.canResolve)'));
    });
  });
}
