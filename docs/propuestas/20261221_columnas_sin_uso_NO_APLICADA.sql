-- PROPUESTA, NO APLICADA. No está en supabase/migrations a propósito.
-- Aplicar solo si el propietario lo autoriza, y después de unir el PR que
-- quita los botones del panel (ese PR sigue enviando estos valores a las RPC
-- admin_settings_update y admin_advanced_settings_update; antes de borrar las
-- columnas hay que quitar esos parámetros de las dos funciones y del panel).
--
-- Verificado el 2026-12-21 en Express Production (zgpijrznvaskgcmauwxx):
-- ninguna función (salvo las de guardado del panel), vista, política, función
-- edge ni código de la app o del panel lee estas columnas.

begin;

-- 1. Columnas sin ningún lector ni botón.
alter table public.app_settings drop column if exists compact_map_markers_enabled;

-- 2. Columnas que solo tienen una función para cambiarlas, que nadie llama.
drop function if exists public.admin_map_follow_cards_set_v1(boolean);
drop function if exists public.admin_moto_offer_unified_set_v1(boolean);
drop function if exists public.admin_passenger_sliding_card_set_v1(boolean);
drop function if exists public.admin_coupon_in_offer_mode_set_v1(boolean);
alter table public.app_settings
  drop column if exists map_follow_cards_enabled,
  drop column if exists moto_offer_unified_enabled,
  drop column if exists passenger_sliding_card_enabled,
  drop column if exists coupon_in_offer_mode_enabled;

-- 3. Valores cuyos botones quitó el PR (requiere antes cambiar la firma de
--    admin_settings_update y admin_advanced_settings_update):
--    ride_enabled, delivery_enabled, service_radius_km, timezone,
--    default_country, support_phone, support_whatsapp, allow_counteroffers,
--    chat_enabled, calls_enabled, sos_enabled, saved_places_enabled,
--    minimum_app_version.

commit;
