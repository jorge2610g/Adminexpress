import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final settings = File('lib/admin_control_sections.dart').readAsStringSync();
  final panel = File('lib/admin_panel.dart').readAsStringSync();

  test('Enlaces y redes muestra la tarjeta de redes sociales', () {
    expect(File('lib/admin_config_pages.dart').readAsStringSync(), contains('AdminSocialLinksSettingsCard(canEdit: canEdit, zoneId: zoneId, zoneOnly: operator)'));
    expect(settings, contains("title: 'Redes sociales'"));
  });

  test('la tarjeta usa las RPC de lectura por ciudad y guardado', () {
    expect(settings, contains("supabase.rpc('admin_app_social_links_scope_v1', params: {'p_zone_id': zoneId})"));
    expect(settings, contains("'admin_app_social_links_save_v1'"));
    expect(settings, contains("'p_country_code': countryCode"));
    expect(settings, contains("'p_zone_id': zoneId"));
    expect(settings, contains("'p_audience': audience"));
    expect(settings, contains("'p_network': network"));
    expect(settings, contains("'p_url': url"));
  });

  test('edita el super admin (y el operador con permiso, solo su ciudad); el resto, solo lectura', () {
    expect(panel, contains("return AdminLinksPage(\n          canEdit: adminAccess['role'] == 'super_admin' && !_readOnly,\n          zoneId: adminZoneId"));
    expect(panel, contains("AdminLinksPage(canEdit: _can('dashboard.edit_social_links'), zoneId: adminZoneId, operator: true)"));
    expect(settings, contains('enabled: widget.canEdit && !hidden'));
    expect(settings, contains('!widget.canEdit || saving'));
  });

  test('valida que el enlace sea https y no supere 300 caracteres', () {
    expect(settings, contains("url.startsWith('https://')"));
    expect(settings, contains('url.length > 300'));
  });
}
