import 'package:adminexpress/admin_restaurant_editor.dart';
import 'package:adminexpress/core/admin_pasted_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void expectPoint(LatLng? p, double lat, double lng) {
  expect(p, isNotNull);
  expect(p!.latitude, closeTo(lat, 0.00001));
  expect(p.longitude, closeTo(lng, 0.00001));
}

const _david = LatLng(8.4273, -82.4309);

void main() {
  group('Plus Code', () {
    test('completo, en mayúsculas o minúsculas y con texto alrededor', () {
      for (final text in [
        '66WV9HRF+P9',
        '66wv9hrf+p9',
        'Local: 66WV9HRF+P9, David, Panamá',
      ]) {
        expectPoint(parsePastedLocation(text), 8.3918125, -82.4265625);
      }
    });

    test('con 11 cifras usa el cuadro más pequeño', () {
      expectPoint(parsePastedLocation('66WV9HRF+P92'), 8.3917625, -82.42660938);
    });

    test('corto de 4 cifras, completado con la referencia', () {
      expectPoint(parsePastedLocation('9HRF+P9 David', reference: _david),
          8.3918125, -82.4265625);
    });

    test('corto de 6 cifras, completado con la referencia', () {
      expectPoint(parsePastedLocation('WV9HRF+P9', reference: _david),
          8.3918125, -82.4265625);
    });

    test('corto cerca del borde de la celda pasa a la celda vecina', () {
      // La referencia está en la celda 8..9 y el punto justo en la 9..10.
      expectPoint(
          parsePastedLocation('2222+22',
              reference: const LatLng(8.99, -82.01)),
          9.0000625, -81.9999375);
      // Y al revés: referencia en 9..10, punto en 8..9.
      expectPoint(
          parsePastedLocation('XXXX+XX',
              reference: const LatLng(9.01, -81.99)),
          8.9999375, -82.0000625);
    });

    test('corto sin referencia: null', () {
      expect(parsePastedLocation('9HRF+P9 David'), isNull);
    });
  });

  group('coordenadas', () {
    test('formatos aceptados', () {
      for (final text in [
        '8.391813, -82.426563',
        '(8.391813, -82.426563)',
        '8.391813 -82.426563',
        '8.391813,-82.426563',
        '8,391813 -82,426563',
        '8,391813, -82,426563',
      ]) {
        expectPoint(parsePastedLocation(text), 8.391813, -82.426563);
      }
    });

    test('negativos (Iquique)', () {
      expectPoint(parsePastedLocation('-20.230700, -70.135700'), -20.2307,
          -70.1357);
    });

    test('fuera de rango o con pocos decimales: null', () {
      expect(parsePastedLocation('98.391813, -82.426563'), isNull);
      expect(parsePastedLocation('8.391813, -182.426563'), isNull);
      expect(parsePastedLocation('8.39, -82.42'), isNull);
    });
  });

  test('enlaces largos de Google Maps', () {
    for (final url in [
      'https://www.google.com/maps/@8.391813,-82.426563,17z',
      'https://www.google.com/maps/place/Local/@8.4,-82.4,17z/data=!3m1!4b1!3d8.391813!4d-82.426563',
      'https://maps.google.com/?q=8.391813,-82.426563',
      'https://www.google.com/maps/search/?api=1&query=8.391813%2C-82.426563',
    ]) {
      expectPoint(parsePastedLocation(url), 8.391813, -82.426563);
    }
  });

  test('una dirección normal se sigue buscando', () {
    for (final text in [
      'Fresia 2039',
      'Av. Balmaceda 123, Iquique',
      'Calle 5, 12',
    ]) {
      expect(parsePastedLocation(text, reference: _david), isNull);
    }
  });

  testWidgets(
      'el editor lleva el pin al código y no cambia la dirección escrita',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const merchant = {
      'id': 'm1',
      'name': 'Local',
      'zone_id': 'z1',
      'address': 'Calle 5, David',
    };
    await tester.pumpWidget(const MaterialApp(
      home: AdminRestaurantEditorPage(
        merchant: merchant,
        categories: [],
        zones: [
          {'id': 'z1', 'center_latitude': 8.4273, 'center_longitude': -82.4309},
        ],
        initialTab: 2,
        preloadedDetail: {'merchant': merchant},
        preloadedUsers: [],
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    final search = find.widgetWithText(TextField, 'Buscar dirección');
    await tester.enterText(search, '9HRF+P9 David');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining(RegExp(r'Ubicación: 8\.39181\d, -82\.42656\d')),
        findsOneWidget);
    expect(find.widgetWithText(TextField, 'Calle 5, David'), findsOneWidget);
  });
}
