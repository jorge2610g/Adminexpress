import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/admin_rain_status_card.dart';

void main() {
  test('titular según el clima', () {
    expect(rainStatusHeadline({'stale': true}), 'Sin dato reciente del clima');
    expect(rainStatusHeadline({'raining_now': true}), 'Está lloviendo ahora');
    expect(rainStatusHeadline({'rain_soon': true}), 'Se espera lluvia pronto');
    expect(rainStatusHeadline({}), 'Sin lluvia');
  });

  test('etiqueta del interruptor', () {
    final rules = [
      {'key': 'rain_surcharge_enabled', 'environment': 'preview', 'country_code': null, 'zone_id': null, 'enabled': true},
      {'key': 'rain_surcharge_enabled', 'environment': 'production', 'country_code': null, 'zone_id': null, 'enabled': false},
    ];
    expect(rainSwitchLabel(rules, 'rain_surcharge_enabled', 'preview'), 'Encendido');
    expect(rainSwitchLabel(rules, 'rain_surcharge_enabled', 'production'), 'Apagado');
    expect(rainSwitchLabel(rules, 'rain_simulation_iquique_enabled', 'preview'), 'Apagado');
  });

  testWidgets('muestra lluvia y que no se cobra', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminRainStatusCard(
            loader: () async => {
              'weather': {
                'raining_now': false,
                'rain_soon': true,
                'precipitation_mm': 0.1,
                'age_minutes': 3,
                'stale': false,
                'source': 'met.no',
              },
              'surcharge_per_km': 0.5,
              'surcharge_max': 5,
              'rules': [],
              'charging_now_if_enabled': false,
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Se espera lluvia pronto'), findsOneWidget);
    expect(find.textContaining('NO se cobra'), findsOneWidget);
  });
}
