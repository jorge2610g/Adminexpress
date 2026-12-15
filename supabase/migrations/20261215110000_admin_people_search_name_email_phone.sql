-- Buscador del panel (admin y operadores): cualquier persona se encuentra por
-- nombre, correo o teléfono.
--  * Teléfono: se comparan solo los dígitos, así «+591 74149382», «741 49382»
--    o «74149382» encuentran +59174149382.
--  * Nombre/correo: sin distinguir tildes ni mayúsculas, y cada palabra puede
--    ir en cualquier orden («jose aguilera» encuentra «José Luis Aguilera»).
--  * Con texto escrito, Conductores muestra también a los conductores que
--    están en modo pasajero y Usuarios muestra todas las cuentas de la zona.
--    Sin texto, las listas siguen separadas por modo como antes.
-- Zona, entorno (Prueba/Producción) y permisos por módulo no cambian.

create or replace function public.admin_search_norm_v1(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select translate(lower(coalesce(p, '')),
    'áàäâãéèëêíìïîóòöôõúùüûñç',
    'aaaaaeeeeiiiiooooouuuunc');
$$;

create or replace function public.admin_person_search_match_v1(
  p_search text, p_name text, p_email text, p_phone text)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  s text := btrim(public.admin_search_norm_v1(p_search));
  d text;
  hay text;
  tok text;
begin
  if s = '' then
    return true;
  end if;
  d := regexp_replace(s, '\D', '', 'g');
  -- Solo números (con +, espacios o guiones): buscar por los dígitos del teléfono.
  if s !~ '[a-z@]' and length(d) >= 3 then
    return regexp_replace(coalesce(p_phone, ''), '\D', '', 'g') like '%' || d || '%';
  end if;
  hay := public.admin_search_norm_v1(
    coalesce(p_name, '') || ' ' || coalesce(p_email, '') || ' ' || coalesce(p_phone, ''));
  foreach tok in array regexp_split_to_array(s, '\s+') loop
    if tok <> '' and position(tok in hay) = 0 then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

revoke all on function public.admin_search_norm_v1(text) from public, anon, authenticated;
revoke all on function public.admin_person_search_match_v1(text, text, text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- Usuarios
create or replace function public.admin_customer_list_v1(p_channel text, p_zone_id uuid, p_search text default null::text, p_limit integer default 50, p_offset integer default 0, p_status text default null::text)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to 'public', 'auth'
as $function$
declare
  v_channel text:=public.normalize_runtime_channel(p_channel);
  v_zone uuid:=public.admin_effective_zone_id(p_zone_id);
  v_search text:=lower(trim(coalesce(p_search,'')));
  v_status text:=lower(trim(coalesce(p_status,'')));
  v_result jsonb;
begin
  perform public.admin_operator_assert_module('users');
  perform public.admin_assert_environment(v_channel);
  if v_status not in ('','pending','active','rejected','blocked','suspended','push_disabled') then
    raise exception 'Filtro de clientes inválido';
  end if;
  with base as (
    select u.id as user_id,u.full_name,au.email,u.phone,u.active_mode,u.account_status,
      u.created_at,z.country_code,z.currency_code,z.name as zone_name,z.city,z.region_department,z.country,
      coalesce(w.balance,0) as balance,
      coalesce(rating.average_rating,0) as rating,
      coalesce(rating.rating_count,0) as rating_count,
      coalesce(trips.completed_trips,0) as completed_trips,
      exists(select 1 from public.native_push_tokens n where n.user_id=u.id and n.channel=v_channel and n.active) as push_active,
      d.approval_status as driver_status,
      (v_channel='preview') as is_qa
    from public.users u
    left join auth.users au on au.id=u.id
    left join public.driver_profiles d on d.id=u.id
    left join public.service_zones z on z.id=coalesce(u.last_zone_id,d.zone_id)
    left join public.account_runtime_bindings rb on rb.user_id=u.id
    left join public.wallet_country_accounts w on w.user_id=u.id and w.country_code=z.country_code and w.channel=v_channel
    left join lateral (
      select round(avg(r.score)::numeric,2) as average_rating,count(*)::integer as rating_count
      from public.ratings r
      join public.trips rated_trip on rated_trip.id=r.trip_id
      join public.ride_requests rated_request on rated_request.id=rated_trip.ride_request_id
      where r.to_user_id=u.id and r.rated_role='passenger'
        and rated_trip.channel=v_channel and rated_request.channel=v_channel
        and rated_request.zone_id=v_zone
        and not public.is_merchant_courier_trip(r.trip_id)
    ) rating on true
    left join lateral (
      select count(*)::integer as completed_trips from public.trips t
      join public.ride_requests rr on rr.id=t.ride_request_id
      where t.passenger_id=u.id and t.status='completed' and t.channel=v_channel
        and rr.channel=v_channel and rr.zone_id=v_zone
    ) trips on true
    where z.id=v_zone
      and (v_search<>'' or coalesce(u.active_mode,'passenger')='passenger' or d.id is null)
      and public.normalize_runtime_channel(coalesce(rb.environment,
        case when exists(select 1 from public.audit_test_group_members m
          join public.audit_test_groups g on g.id=m.group_id
          where m.user_id=u.id and m.enabled and g.active) then 'preview' else 'production' end))=v_channel
      and public.admin_person_search_match_v1(v_search,u.full_name,au.email,u.phone)
  ), filtered as (
    select * from base where v_status=''
      or (v_status='pending' and account_status='pending')
      or (v_status='active' and account_status='active')
      or (v_status='rejected' and driver_status='rejected')
      or (v_status='blocked' and account_status='blocked')
      or (v_status='suspended' and account_status='suspended')
      or (v_status='push_disabled' and not push_active)
  )
  select jsonb_build_object(
    'total',(select count(*) from filtered),
    'rows',coalesce((select jsonb_agg(to_jsonb(page_row) order by page_row.created_at desc,page_row.full_name)
      from (select * from filtered order by created_at desc,full_name
        limit greatest(1,least(coalesce(p_limit,50),500)) offset greatest(0,coalesce(p_offset,0))) page_row),'[]'::jsonb)
  ) into v_result;
  return v_result;
end $function$;

-- ---------------------------------------------------------------- Conductores (conteo)
create or replace function public.admin_driver_count_v2(p_channel text default 'production'::text, p_zone_id uuid default null::uuid, p_search text default null::text, p_status text default null::text)
 returns integer
 language plpgsql
 stable security definer
 set search_path to 'public', 'auth'
as $function$
declare
  v_channel text := public.normalize_runtime_channel(p_channel);
  v_zone uuid := public.admin_effective_zone_id(p_zone_id);
  v_search text := lower(trim(coalesce(p_search, '')));
  v_status text := lower(trim(coalesce(p_status, '')));
begin
  perform public.admin_operator_assert_module('drivers');
  perform public.admin_assert_environment(public.normalize_runtime_channel(p_channel));
  return (
    select count(*)::integer
    from public.driver_profiles d
    join public.users u on u.id = d.id
    left join auth.users au on au.id = d.id
    left join public.account_runtime_bindings rb on rb.user_id = d.id
    where d.zone_id = v_zone
      and public.normalize_runtime_channel(
        coalesce(
          rb.environment,
          case when exists(
            select 1
            from public.audit_test_group_members m
            join public.audit_test_groups g on g.id = m.group_id
            where m.user_id = d.id and m.enabled = true and g.active = true
          ) then 'preview' else 'production' end
        )
      ) = v_channel
      and public.admin_person_search_match_v1(v_search, u.full_name, au.email, u.phone)
      and (case when v_status = 'passenger_mode' then (d.approval_status = 'approved' and coalesce(u.active_mode,'passenger') <> 'driver') when v_status = '' then (v_search <> '' or d.approval_status <> 'approved' or coalesce(u.active_mode,'passenger') = 'driver') else (d.approval_status = v_status and (v_search <> '' or d.approval_status <> 'approved' or coalesce(u.active_mode,'passenger') = 'driver')) end)
  );
end;
$function$;

-- ---------------------------------------------------------------- Conductores (lista)
create or replace function public.admin_driver_list_v5(p_channel text default 'production'::text, p_zone_id uuid default null::uuid, p_search text default null::text, p_limit integer default 50, p_offset integer default 0, p_status text default null::text)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to 'public', 'auth'
as $function$
declare
  v_channel text := public.normalize_runtime_channel(p_channel);
  v_zone uuid := public.admin_effective_zone_id(p_zone_id);
  v_search text := lower(trim(coalesce(p_search, '')));
  v_status text := lower(trim(coalesce(p_status, '')));
begin
  perform public.admin_operator_assert_module('drivers');
  perform public.admin_assert_environment(public.normalize_runtime_channel(p_channel));
  return (
    select coalesce(jsonb_agg(x.row order by x.ord), '[]'::jsonb)
    from (
      select
        row_number() over (
          order by
            case d.approval_status when 'pending' then 0 when 'approved' then 1 else 2 end,
            d.created_at desc
        ) as ord,
        jsonb_build_object(
          'user_id', d.id,
          'full_name', u.full_name,
          'email', au.email,
          'phone', u.phone,
          'approval_status', d.approval_status,
          'online_status', d.online_status,
          'license_number', d.license_number,
          'vehicle_summary', d.vehicle_summary,
          'city', d.city,
          'rating', d.rating,
          'completed_trips', d.completed_trips,
          'zone_id', d.zone_id,
          'zone_key', z.zone_key,
          'zone_name', z.name,
          'country', z.country,
          'country_code', z.country_code,
          'currency_code', z.currency_code,
          'latitude', d.latitude,
          'longitude', d.longitude,
          'heading_degrees', d.heading_degrees,
          'location_updated_at', d.location_updated_at,
          'is_qa',
            (
              exists(
                select 1
                from public.audit_test_group_members m
                join public.audit_test_groups g on g.id = m.group_id
                where m.user_id = d.id and m.enabled = true and g.active = true
              )
              or lower(coalesce(au.email, '')) like 'qa-%@expressdelivery.pro'
              or lower(coalesce(u.full_name, '')) like 'qa %'
            ),
          'created_at', d.created_at
        ) as row
      from public.driver_profiles d
      join public.users u on u.id = d.id
      left join auth.users au on au.id = d.id
      left join public.service_zones z on z.id = d.zone_id
      left join public.account_runtime_bindings rb on rb.user_id = d.id
      where d.zone_id = v_zone
        and public.normalize_runtime_channel(
          coalesce(
            rb.environment,
            case when exists(
              select 1
              from public.audit_test_group_members m
              join public.audit_test_groups g on g.id = m.group_id
              where m.user_id = d.id and m.enabled = true and g.active = true
            ) then 'preview' else 'production' end
          )
        ) = v_channel
        and public.admin_person_search_match_v1(v_search, u.full_name, au.email, u.phone)
        and (case when v_status = 'passenger_mode' then (d.approval_status = 'approved' and coalesce(u.active_mode,'passenger') <> 'driver') when v_status = '' then (v_search <> '' or d.approval_status <> 'approved' or coalesce(u.active_mode,'passenger') = 'driver') else (d.approval_status = v_status and (v_search <> '' or d.approval_status <> 'approved' or coalesce(u.active_mode,'passenger') = 'driver')) end)
      order by ord
      limit greatest(1, least(coalesce(p_limit, 50), 500))
      offset greatest(0, coalesce(p_offset, 0))
    ) x
  );
end;
$function$;

-- ---------------------------------------------------------------- Operadores (buscar usuario de la zona)
create or replace function public.admin_user_list_v4(p_channel text default 'production'::text, p_zone_id uuid default null::uuid, p_search text default null::text, p_limit integer default 100, p_offset integer default 0)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to 'public', 'auth'
as $function$
declare
  v_channel text:=public.normalize_runtime_channel(p_channel);
  v_zone uuid:=public.admin_effective_zone_id(p_zone_id);
  v_search text:=lower(trim(coalesce(p_search,'')));
begin
  perform public.admin_operator_assert_module('users');
  -- Control 2026-10-15: el entorno debe estar permitido a esta cuenta
  perform public.admin_assert_environment(public.normalize_runtime_channel(p_channel));
  return (
    select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb)
    from (
      select
        u.id as user_id,u.full_name,au.email,u.phone,u.active_mode,u.account_status,
        d.approval_status as driver_status,
        coalesce(u.last_zone_id,d.zone_id) as zone_id,
        z.zone_key,z.name as zone_name,z.city,z.region_department,
        z.country,z.country_code,u.created_at,
        (v_channel='preview') as is_qa
      from public.users u
      left join auth.users au on au.id=u.id
      left join public.driver_profiles d on d.id=u.id
      left join public.service_zones z on z.id=coalesce(u.last_zone_id,d.zone_id)
      left join public.account_runtime_bindings rb on rb.user_id=u.id
      where z.id=v_zone
        and public.normalize_runtime_channel(
          coalesce(
            rb.environment,
            case when exists(
              select 1
              from public.audit_test_group_members m
              join public.audit_test_groups g on g.id=m.group_id
              where m.user_id=u.id and m.enabled=true and g.active=true
            ) then 'preview' else 'production' end
          )
        )=v_channel
        and public.admin_person_search_match_v1(v_search,u.full_name,au.email,u.phone)
      order by u.created_at desc
      limit greatest(1,least(coalesce(p_limit,100),500))
      offset greatest(0,coalesce(p_offset,0))
    ) x
  );
end;
$function$;

-- ---------------------------------------------------------------- Billeteras
create or replace function public.admin_wallets_list_v1(p_zone_id uuid, p_role text default 'all'::text, p_filter text default 'all'::text, p_search text default null::text, p_limit integer default 50, p_offset integer default 0)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  s jsonb; v_zone uuid; v_channel text; v_country text; v_currency text;
  v_role text := lower(trim(coalesce(p_role,'all')));
  v_filter text := lower(trim(coalesce(p_filter,'all')));
  v_search text := nullif(trim(coalesce(p_search,'')),'');
  v_limit integer := greatest(1, least(coalesce(p_limit,50), 200));
  v_offset integer := greatest(0, coalesce(p_offset,0));
  r jsonb;
begin
  if v_role not in ('all','driver','passenger') then raise exception 'Filtro de usuario inválido'; end if;
  if v_filter not in ('all','debt','balance') then raise exception 'Filtro de saldo inválido'; end if;
  s := public.admin_wallet_scope_v1(p_zone_id);
  v_zone := (s->>'zone_id')::uuid; v_channel := s->>'channel';
  v_country := s->>'country_code'; v_currency := s->>'currency_code';
  with base as (
    select u.id as user_id, u.full_name, u.phone, au.email,
      case when dp.id is null then 'passenger' else 'driver' end as role,
      coalesce(w.balance,0) as balance,
      coalesce(w.currency, v_currency) as currency_code,
      (select count(*) from public.wallet_transactions t where t.user_id=u.id and t.country_code=v_country and t.channel=v_channel) as tx_count,
      (select count(*) from public.wallet_withdrawal_requests q where q.user_id=u.id and q.status='pending' and q.channel=v_channel) as pending_withdrawals,
      greatest(w.updated_at, (select max(t.created_at) from public.wallet_transactions t where t.user_id=u.id and t.country_code=v_country and t.channel=v_channel)) as last_activity
    from public.users u
    left join auth.users au on au.id = u.id
    left join public.driver_profiles dp on dp.id = u.id
    left join public.wallet_country_accounts w on w.user_id = u.id and w.country_code = v_country and w.channel = v_channel
    where u.account_status = 'active'
      and (dp.zone_id = v_zone or (dp.id is null and u.last_zone_id = v_zone))
      and (v_channel <> 'preview' or public.is_active_audit_user(u.id))
      and (v_channel <> 'production' or not public.is_active_audit_user(u.id))
      and (v_role = 'all' or (v_role = 'driver' and dp.id is not null) or (v_role = 'passenger' and dp.id is null))
      and public.admin_person_search_match_v1(v_search, u.full_name, au.email, u.phone)
  ), filtered as (
    select * from base where v_filter = 'all' or (v_filter = 'debt' and balance < 0) or (v_filter = 'balance' and balance > 0)
  )
  select jsonb_build_object('currency_code', v_currency, 'total', (select count(*) from filtered),
    'rows', coalesce((select jsonb_agg(to_jsonb(x)) from (select * from filtered order by last_activity desc nulls last, full_name limit v_limit offset v_offset) x), '[]'::jsonb)) into r;
  return r;
end; $function$;

-- ---------------------------------------------------------------- Suscripciones de conductores
create or replace function public.admin_driver_subscriptions_channel_v1(p_search text, p_zone_key text, p_channel text)
 returns table(driver_id uuid, full_name text, email text, phone text, approval_status text, online_status text, subscription_status text, plan_id bigint, plan_name text, started_at timestamp with time zone, expires_at timestamp with time zone, remaining_seconds bigint)
 language plpgsql
 stable security definer
 set search_path to 'public', 'auth'
as $function$
declare
  v_zone_id uuid;
  v_channel text := lower(trim(coalesce(p_channel, '')));
begin
  if not public.admin_environment_allowed(v_channel) then
    raise exception 'No autorizado para consultar este entorno';
  end if;
  if coalesce(trim(p_zone_key), '') <> '' then
    select z.id into v_zone_id
    from public.service_zones z
    where z.zone_key = lower(trim(p_zone_key))
    limit 1;
  end if;

  return query
  select
    dp.id::uuid,
    coalesce(u.full_name, '')::text,
    coalesce(au.email, '')::text,
    coalesce(u.phone, '')::text,
    coalesce(dp.approval_status, '')::text,
    coalesce(dp.online_status, '')::text,
    coalesce(ds.status, 'inactive')::text,
    ds.plan_id::bigint,
    dsp.name::text,
    ds.started_at::timestamptz,
    ds.expires_at::timestamptz,
    case when ds.expires_at is null then 0::bigint
      else greatest(0::bigint, extract(epoch from (ds.expires_at - now()))::bigint)
    end::bigint
  from public.driver_profiles dp
  left join public.users u on u.id = dp.id
  left join auth.users au on au.id = dp.id
  left join public.driver_subscriptions ds on ds.driver_id = dp.id
  left join public.driver_subscription_plans dsp on dsp.id = ds.plan_id
  where (v_zone_id is null or dp.zone_id = v_zone_id)
    and public.admin_user_runtime_environment(dp.id) = v_channel
    and public.admin_person_search_match_v1(p_search, u.full_name, au.email, u.phone)
  order by coalesce(ds.expires_at, 'epoch'::timestamptz) desc,
    coalesce(u.full_name, au.email::text, '');
end;
$function$;
