import 'dart:io';

import 'package:adminexpress/admin_shell.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final panel = File('lib/admin_panel.dart').readAsStringSync();

  test('Beneficios usa el último índice real y abre su página', () {
    final sectionsStart = panel.indexOf(
      'static const sections = <(String, IconData)>[',
    );
    final sectionsEnd = panel.indexOf('\n  ];', sectionsStart);
    expect(sectionsStart, isNonNegative);
    expect(sectionsEnd, greaterThan(sectionsStart));
    final sectionBlock = panel.substring(sectionsStart, sectionsEnd);
    final labels = RegExp(r"\('([^']+)',\s*Icons\.[^)]+\)")
        .allMatches(sectionBlock)
        .map((match) => match.group(1)!)
        .toList();

    expect(labels, hasLength(46));
    expect(labels[24], 'Delivery Fase 2 / Express Plus');
    expect(labels[35], 'Beneficios Express');
    expect(labels[36], 'Banners publicitarios');
    expect(labels[37], 'Asesores de ventas');
    expect(labels[38], 'Billeteras');
    expect(labels[39], 'Viajes sospechosos');
    expect(labels[40], 'Solicitudes de conductores');
    expect(labels[41], 'Soporte');
    expect(labels[42], 'Tutoriales');
    expect(labels[43], 'Pedidos y viajes');
    expect(labels[44], 'Reglas de viajes');
    expect(labels[45], 'Enlaces y redes');
    // Junta Viajes, Envíos, Pedidos y Despacho manual: esas entradas ya no están en el menú.
    expect(panel, contains("39: 'trips'"));
    expect(panel, contains("35: 'benefits'"));
    expect(panel, contains("if (index == 35 && adminAccess['role'] == 'super_admin')"));
    expect(panel, contains("36: 'passenger_ads'"));
    expect(panel, contains("if (index == 36 && adminAccess['role'] == 'super_admin')"));
    expect(panel, contains('case 35 || 25 || 29 || 36:'));
    expect(panel, contains('programs: _sectionAllowed(35),'));
    expect(panel, contains('_sectionChannel(35)'));

    final environmentBlock = RegExp(
      r'static const Set<int> _environmentFilteredSections = <int>\{([^}]+)\}',
    ).firstMatch(panel);
    expect(environmentBlock, isNotNull);
    final environmentIndices = RegExp(r'\d+')
        .allMatches(environmentBlock!.group(1)!)
        .map((match) => int.parse(match.group(0)!))
        .toSet();
    // Precios: servicios, lugares y cobros, y demanda se ven por Prueba o Producción.
    expect(environmentIndices, containsAll([8, 16, 28, 35]));
  });

  test('el menú reúne en 18 módulos todas las pantallas y no repite ninguna', () {
    final items = [for (final group in adminMenu) ...group.$2];
    expect(items.map((i) => i.label), [
      'Inicio', 'En vivo', 'Pedidos y viajes', 'Alertas', 'Soporte', 'Conductores', 'Solicitudes', 'Clientes', 'Equipo',
      'Restaurantes y Súper', 'Servicios y precios', 'Promociones', 'Asesores de ventas', 'Dinero', 'Avisos y tutoriales',
      'Ciudades', 'Reportes', 'App y pruebas',
    ]);
    final sections = [for (final item in items) ...item.sections];
    expect(sections.toSet().length, sections.length);
    // Las que faltan viven dentro de otra: 2, 3, 13 y 26 en «Pedidos y viajes»; 17 en Ciudades; 30, 31 y 34 en
    // Restaurantes; 24, 27, 18 y 19 ya no tienen pantalla propia.
    expect(
      {for (var s = 0; s < 46; s++) s}.difference(sections.toSet()),
      {2, 3, 13, 17, 18, 19, 24, 26, 27, 30, 31, 34},
    );
    // Cada pantalla que comparte módulo tiene nombre de pestaña.
    for (final item in items.where((i) => i.sections.length > 1)) {
      expect(adminTabLabels.keys, containsAll(item.sections));
    }
    expect(adminMenuItemOf(33)!.label, 'Dinero');
  });

  test('un solo selector cambia los datos de todo el panel', () {
    final panel = File('lib/admin_panel.dart').readAsStringSync();
    expect(panel, contains('for (final index in _environmentFilteredSections) {\n      _sectionEnvironmentFilters[index] = value;'));
    expect(panel, contains("? 'Producción y Prueba'"));
    // Billeteras y documentos lo reciben del servidor: tiene que saber cuál está elegido.
    expect(panel, contains('setAdminEnvironmentHeader(value);'));
  });
}
