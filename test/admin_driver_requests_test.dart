import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/admin_driver_requests.dart';

void main() {
  final sql = File(
    'supabase/migrations/20261124180000_driver_profile_change_requests.sql',
  ).readAsStringSync();

  test('las RPC del panel existen en la migración o en las ya aplicadas', () {
    expect(sql, contains('function public.${AdminDriverRequestsRpc.list}('));
    expect(sql, contains('function public.${AdminDriverRequestsRpc.review}('));
  });

  test('títulos de solicitud en lenguaje del propietario', () {
    expect(AdminDriverRequestsRpc.title({'request_kind': 'photo'}),
        'Quiere cambiar su foto de perfil');
    expect(AdminDriverRequestsRpc.title({'request_kind': 'name'}),
        'Quiere cambiar su nombre');
    expect(AdminDriverRequestsRpc.title({'request_kind': 'phone'}),
        'Quiere cambiar su teléfono');
    expect(
      AdminDriverRequestsRpc.title(
          {'request_kind': 'service', 'service_key': 'parcel'}),
      contains('Paquetería'),
    );
  });

  test('el rechazo de un servicio usa su RPC con motivo y la bandeja separa servicios', () {
    expect(AdminDriverRequestsRpc.rejectPermission,
        'admin_reject_driver_work_permission');
    final page = File('lib/admin_driver_requests.dart').readAsStringSync();
    expect(page, contains('Solicitudes de servicio'));
    expect(page, contains("'p_reason': reason"));
    expect(page, contains("r['request_kind'] == 'service'"));
  });

  test('los documentos por revisar siguen la ciudad elegida, en la lista y en el número del menú', () {
    for (final path in ['lib/admin_driver_requests.dart', 'lib/admin_panel.dart']) {
      final calls = RegExp(r"admin_document_review_overview_v1',\s*params: \{([^}]*)\}")
          .allMatches(File(path).readAsStringSync()).toList();
      expect(calls, hasLength(1), reason: path);
      expect(calls.single.group(1), contains("'p_zone_id': zone"), reason: path);
    }
  });
}
