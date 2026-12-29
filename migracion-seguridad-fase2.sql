-- ============================================================================
-- Seguridad fase 2 · cierre de huecos antes del lanzamiento de Visadus (28 dic 2026)
-- Proyecto Supabase: jkwhysytxypajunivqmc
--
-- NO está aplicada: Yeray la pega en el editor SQL de Supabase. Es repetible (idempotente).
-- Requiere que ya estén aplicadas migracion-seguridad-pagos.sql y migracion-barrera-login.sql.
--
-- Qué hace
--   1. LÍMITE DE INTENTOS EN TODAS LAS FUNCIONES DE ATLETA. La migración anterior solo limitó client_login y
--      client_gate; las otras ~30 funciones que reciben usuario+contraseña (chat_list, client_get, client_save…)
--      seguían permitiendo probar contraseñas sin límite. Aquí cada una pasa a llamarse <nombre>_raw (cerrada al
--      navegador) y se crea una función con el nombre original que primero comprueba el bloqueo (8 fallos → 15 min)
--      y luego llama a la _raw. La respuesta y los parámetros no cambian: la app no necesita cambios.
--   2. NUTRICIÓN BLOQUEADA EN LA BASE DE DATOS. Si los cobros están encendidos y el entrenador no tiene el
--      complemento «nut» activo, no puede (ni su atleta) cambiar el plan de comidas guardado en clients.data
--      (claves nut, rcx, nfase, nmac, nutAuto). Los datos ya guardados se conservan. Nutricionistas, administración
--      y el servidor de pagos no se ven afectados.
--
-- Qué NO hace (ver informe): complemento «Herramientas» (los cálculos se hacen en el navegador y no guardan datos
-- propios que bloquear), push_who (tiene parámetros OUT y queda sin límite de intentos), cierre total del bucket chat.
--
-- Marcha atrás de la parte 1 (si algo fallara): para cada función f con f_raw:
--   drop function public.f(<args>);  alter function public.f_raw(<args>) rename to f;
--   grant execute on function public.f(<args>) to anon, authenticated;
-- ============================================================================

-- ---------- 1a. Puerta común de comprobación ----------
-- Comprueba el bloqueo, verifica la contraseña UNA vez por transacción y anota el acierto/fallo.
-- Si el usuario o la contraseña no vienen (null), no hace nada: la función de verdad ya responderá «no».
create or replace function public.nx_auth_gate(p_u text, p_p text) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare k text := lower(coalesce(p_u, '')); ok boolean;
begin
  if p_u is null or p_p is null or position('@' in p_u) > 0 then return; end if;
  if coalesce(current_setting('nx.gate', true), '') = k || ':' || md5(p_p) then return; end if;  -- ya verificado en esta llamada
  perform public.nx_login_check(p_u);
  select exists (select 1 from clients where usr = k and pwd = crypt(p_p, pwd)) into ok;
  perform public.nx_login_note(p_u, ok);
  if ok then perform set_config('nx.gate', k || ':' || md5(p_p), true); end if;
end $$;
revoke all on function public.nx_auth_gate(text, text) from public, anon, authenticated;

-- ---------- 1b. Envolver cada función de atleta (usuario + contraseña) ----------
do $$
declare
  f record; v_sig text; v_def text; v_call text; v_ret text; v_body text; v_all text;
begin
  for f in
    select p.oid, p.proname, p.proretset, p.prorettype,
           pg_get_function_identity_arguments(p.oid) as ident,
           pg_get_function_arguments(p.oid)          as args,
           pg_get_function_result(p.oid)             as res,
           p.proargnames, p.pronargs
      from pg_proc p
     where p.pronamespace = 'public'::regnamespace
       and p.prokind = 'f'
       and p.proname not like '%\_raw'
       and p.proname not in ('client_login', 'client_gate', 'nx_auth_gate')
       and p.proargnames[1:2] = array['p_u', 'p_p']
       and not exists (select 1 from unnest(coalesce(p.proargmodes, '{}')) m where m not in ('i', 't'))   -- sin parámetros OUT (RETURNS TABLE sí vale)
       and pg_get_function_arguments(p.oid) ~ '^p_u text, p_p text'
       and not exists (  -- ya envuelta
             select 1 from pg_proc r where r.pronamespace = 'public'::regnamespace and r.proname = p.proname || '_raw')
  loop
    -- llamada con argumentos por nombre
    select string_agg(format('%I => %I', n, n), ', ' order by ord) into v_call
      from unnest(f.proargnames[1:f.pronargs]) with ordinality as t(n, ord);
    execute format('alter function public.%I(%s) rename to %I', f.proname, f.ident, f.proname || '_raw');
    execute format('revoke all on function public.%I(%s) from public, anon, authenticated', f.proname || '_raw', f.ident);
    if f.res = 'void' then
      v_body := format('perform public.nx_auth_gate(p_u, p_p); perform public.%I(%s);', f.proname || '_raw', v_call);
    elsif f.proretset then
      v_body := format('perform public.nx_auth_gate(p_u, p_p); return query select * from public.%I(%s);', f.proname || '_raw', v_call);
    else
      v_body := format('perform public.nx_auth_gate(p_u, p_p); return public.%I(%s);', f.proname || '_raw', v_call);
    end if;
    execute format($d$create or replace function public.%I(%s) returns %s language plpgsql security definer set search_path = public, extensions as $b$ begin %s end $b$ $d$,
                   f.proname, f.args, f.res, v_body);
    execute format('revoke all on function public.%I(%s) from public', f.proname, f.ident);
    execute format('grant execute on function public.%I(%s) to anon, authenticated', f.proname, f.ident);
    raise notice 'envuelta: %(%)', f.proname, f.ident;
  end loop;
end $$;

-- ---------- 2. Nutrición: bloqueo en la base de datos ----------
create or replace function public.clients_guard_nut() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_coach uuid; k text;
begin
  if tg_op <> 'UPDATE' then return new; end if;
  if coalesce(auth.role(), '') = 'service_role' or coalesce(current_setting('nx.admin', true), '') = '1' then return new; end if;
  if coalesce((select is_nutri()), false) or coalesce((select is_admin()), false) then return new; end if;
  v_coach := coalesce(new.coach_id, new.coach);
  if v_coach is null then return new; end if;   -- atleta sin entrenador: no depende de ningún complemento
  if not coalesce((select (value)::text::boolean from app_config where key = 'cobro_entrenadores'), false) then return new; end if;
  if 'nut' = any (coalesce(public.nx_coach_addons(v_coach), '{}'::text[])) then return new; end if;
  -- sin complemento: se conservan los valores anteriores de las claves de nutrición
  foreach k in array array['nut', 'rcx', 'nfase', 'nmac', 'nutAuto'] loop
    if (new.data -> k) is distinct from (old.data -> k) then
      new.data := case when old.data ? k then jsonb_set(new.data, array[k], old.data -> k) else new.data - k end;
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists clients_guard_nut_trg on public.clients;
create trigger clients_guard_nut_trg before update on public.clients
  for each row when (old.data is distinct from new.data) execute function public.clients_guard_nut();

-- Comprobación rápida tras aplicar (solo lectura):
--   select proname from pg_proc where pronamespace='public'::regnamespace and proname like '%\_raw' order by 1;
