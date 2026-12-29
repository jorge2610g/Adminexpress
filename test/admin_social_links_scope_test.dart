import 'package:adminexpress/admin_control_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _iquique = {
  'zone_id': 'iq', 'zone_name': 'Iquique', 'country_code': 'CL', 'country_name': 'Chile', //
};

Map<String, dynamic> _link(String level, String network, String url, [String audience = 'passenger']) =>
    {'level': level, 'audience': audience, 'network': network, 'url': url};

typedef _Saved = (String, String, String?, String?, String?);

Future<List<_Saved>> _open(WidgetTester tester, List<Map<String, dynamic>> links,
    {String? zoneId = 'iq', bool canEdit = true}) async {
  final saved = <_Saved>[];
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: AdminSocialLinksSettingsCard(
          canEdit: canEdit,
          zoneId: zoneId,
          loader: (zone) async => {if (zone != null) ..._iquique, 'links': links},
          saver: (audience, network, url, country, zone) async => saved.add((audience, network, url, country, zone)),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return saved;
}

Finder _field(String key) => find.byKey(ValueKey('social-passenger:$key'));
Finder _button(String key) => find.byKey(ValueKey('social-save-passenger:$key'));
Finder _hide(String key) => find.byKey(ValueKey('social-hide-passenger:$key'));

void main() {
  final general = [
    for (final n in ['tiktok', 'facebook', 'instagram']) _link('general', n, 'https://general/$n'),
  ];

  testWidgets('abre en la ciudad elegida y dice de dónde sale cada enlace', (tester) async {
    await _open(tester, [
      ...general,
      _link('country', 'instagram', 'https://chile/ig'),
      _link('zone', 'tiktok', 'https://iquique/tt'),
    ]);
    expect(find.text('Iquique'), findsOneWidget);
    expect(find.text('Todo Chile'), findsOneWidget);
    expect(find.text('General'), findsOneWidget);
    expect(tester.widget<TextField>(_field('tiktok')).controller!.text, 'https://iquique/tt');
    expect(find.text('Se ve el general: https://general/facebook'), findsOneWidget);
    expect(find.text('Se ve el de Chile: https://chile/ig'), findsOneWidget);
  });

  testWidgets('guarda en la ciudad, en el país o en lo general según la pestaña', (tester) async {
    final saved = await _open(tester, general);
    await tester.enterText(_field('tiktok'), 'https://iquique/tt');
    await tester.tap(_button('tiktok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todo Chile'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field('tiktok')).controller!.text, isEmpty);
    await tester.enterText(_field('tiktok'), 'https://chile/tt');
    await tester.tap(_button('tiktok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    expect(_hide('tiktok'), findsNothing);
    await tester.enterText(_field('tiktok'), '');
    await tester.tap(_button('tiktok'));
    await tester.pumpAndSettle();
    expect(saved, [
      ('passenger', 'tiktok', 'https://iquique/tt', null, 'iq'),
      ('passenger', 'tiktok', 'https://chile/tt', 'CL', null),
      ('passenger', 'tiktok', '', null, null),
    ]);
  });

  testWidgets('vaciar vuelve a lo de arriba; «No mostrar» lo oculta y se puede deshacer', (tester) async {
    final saved = await _open(tester, [...general, _link('zone', 'tiktok', 'https://iquique/tt')]);
    await tester.enterText(_field('tiktok'), '');
    await tester.tap(_button('tiktok'));
    await tester.pumpAndSettle();
    expect(find.text('Se ve el general: https://general/tiktok'), findsOneWidget);
    await tester.tap(_hide('tiktok'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field('tiktok')).enabled, isFalse);
    await tester.tap(_hide('tiktok'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field('tiktok')).enabled, isTrue);
    expect(saved, [
      ('passenger', 'tiktok', null, null, 'iq'),
      ('passenger', 'tiktok', '', null, 'iq'),
      ('passenger', 'tiktok', null, null, 'iq'),
    ]);
  });

  testWidgets('un enlace sin https no se guarda', (tester) async {
    final saved = await _open(tester, general);
    await tester.enterText(_field('facebook'), 'facebook.com/express');
    await tester.tap(_button('facebook'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.text('El enlace debe empezar con https://'), findsOneWidget);
  });

  testWidgets('sin ciudad elegida solo está lo general', (tester) async {
    await _open(tester, general, zoneId: null);
    expect(find.text('Todo Chile'), findsNothing);
    expect(find.textContaining('Elige una ciudad arriba'), findsOneWidget);
    expect(tester.widget<TextField>(_field('tiktok')).controller!.text, 'https://general/tiktok');
  });

  testWidgets('quien no es super admin no puede cambiar nada', (tester) async {
    await _open(tester, general, canEdit: false);
    expect(tester.widget<TextField>(_field('tiktok')).enabled, isFalse);
    expect(tester.widget<FilledButton>(_button('tiktok')).onPressed, isNull);
    expect(tester.widget<CheckboxListTile>(_hide('tiktok')).onChanged, isNull);
  });
}
