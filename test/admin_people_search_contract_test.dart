import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final sql = File(
    'supabase/migrations/20261215110000_admin_people_search_name_email_phone.sql',
  ).readAsStringSync();

  test('una sola regla de búsqueda: nombre, correo y teléfono por dígitos', () {
    expect(sql, contains('create or replace function public.admin_person_search_match_v1('));
    expect(sql, contains("d := regexp_replace(s, '\\D', '', 'g');"));
    expect(sql, contains("regexp_replace(coalesce(p_phone, ''), '\\D', '', 'g') like '%' || d || '%'"));
    expect(sql, contains("coalesce(p_name, '') || ' ' || coalesce(p_email, '') || ' ' || coalesce(p_phone, '')"));
    expect(sql, contains("foreach tok in array regexp_split_to_array(s, '\\s+') loop"));
    expect(sql, contains("'áàäâãéèëêíìïîóòöôõúùüûñç'"));
  });

  test('todos los buscadores de personas del panel usan la misma regla', () {
    for (final fn in [
      'admin_customer_list_v1',
      'admin_driver_count_v2',
      'admin_driver_list_v5',
      'admin_user_list_v4',
      'admin_wallets_list_v1',
      'admin_driver_subscriptions_channel_v1',
    ]) {
      expect(sql, contains('create or replace function public.$fn('), reason: fn);
    }
    expect(
      RegExp(r'public\.admin_person_search_match_v1\(').allMatches(sql).length,
      greaterThanOrEqualTo(6),
    );
    expect(sql, isNot(contains("lower(coalesce(u.phone,'')) like '%'||v_search||'%'")));
  });

  test('al buscar aparecen todos; sin texto las listas siguen separadas por modo', () {
    expect(sql, contains("(v_search<>'' or coalesce(u.active_mode,'passenger')='passenger' or d.id is null)"));
    expect(sql, contains("when v_status = '' then (v_search <> '' or d.approval_status <> 'approved'"));
  });

  test('permisos, zona y entorno se mantienen', () {
    expect(sql, contains("perform public.admin_operator_assert_module('users');"));
    expect(sql, contains("perform public.admin_operator_assert_module('drivers');"));
    expect(sql, contains('public.admin_effective_zone_id(p_zone_id)'));
    expect(sql, contains('public.admin_assert_environment('));
    expect(sql, contains('revoke all on function public.admin_person_search_match_v1(text, text, text, text) from public, anon, authenticated;'));
  });
}
