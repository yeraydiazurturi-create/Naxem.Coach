-- ============================================================================
-- v184 · Seguridad de pagos y acceso (revisión del 22 dic 2026)
-- Proyecto Supabase: jkwhysytxypajunivqmc
--
-- NO está aplicada: Yeray la pega en el editor SQL de Supabase. Es repetible (idempotente).
--
-- IMPORTANTE (orden): aplícala JUNTO con la publicación del PR 50 (plan único y complementos),
-- que es el que añade en la web la pantalla para activar «Mi biblioteca». Si se aplica antes,
-- un entrenador sin ese complemento no podrá guardar rutinas ni ejercicios propios.
-- Requiere que ya exista migracion-plan-unico-complementos.sql (coaches.addons y nx_coach_addons).
--
-- Qué hace
--   1. «Mi biblioteca» (complemento bib): el servidor exige el complemento para CREAR o EDITAR
--      ejercicios y rutinas propios. Ver y borrar lo ya guardado sigue permitido. La biblioteca
--      común, los vídeos de bienvenida y las recetas no cambian.
--   2. Límite de intentos en el acceso de los atletas: 8 contraseñas erróneas seguidas de un mismo
--      usuario bloquean ese usuario 15 minutos (sirve para client_login y client_gate).
--   3. El entrenador ya no puede escribir directamente premium, premium_sub_id ni los datos de
--      Stripe de un atleta (solo el servidor de pagos). «Marcar pagado» (coach_set_paid) no cambia.
-- Nutrición y Herramientas NO se bloquean aquí: sus datos viven dentro del JSON de cada atleta y
-- hay que bloquearlos con un cambio aparte (ver informe).
-- ============================================================================

-- ---------- 1. Complemento «Mi biblioteca» exigido por el servidor ----------
create or replace function public.nx_has_addon(p_key text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(p_key = any (public.nx_coach_addons(auth.uid())), false)
$$;
revoke all on function public.nx_has_addon(text) from public, anon;
grant execute on function public.nx_has_addon(text) to authenticated;

drop policy if exists library_insert on public.library;
create policy library_insert on public.library for insert to authenticated
  with check ((coach = (select auth.uid()))
          and (kind <> all (array['recipe'::text, 'routine'::text]))
          and ((kind <> 'exercise'::text) or (publica = false))
          and ((kind <> 'exercise'::text) or public.nx_has_addon('bib')));

drop policy if exists library_update on public.library;
create policy library_update on public.library for update to authenticated
  using ((coach = (select auth.uid())) and (kind <> all (array['recipe'::text, 'routine'::text])))
  with check ((coach = (select auth.uid()))
          and (kind <> all (array['recipe'::text, 'routine'::text]))
          and ((kind <> 'exercise'::text) or (publica = false))
          and ((kind <> 'exercise'::text) or public.nx_has_addon('bib')));

drop policy if exists library_routine_own_insert on public.library;
create policy library_routine_own_insert on public.library for insert to public
  with check ((coach = (select auth.uid())) and (kind = 'routine'::text) and (publica = false)
          and public.nx_has_addon('bib'));

drop policy if exists library_routine_own_update on public.library;
create policy library_routine_own_update on public.library for update to public
  using ((coach = (select auth.uid())) and (kind = 'routine'::text) and (publica = false))
  with check ((coach = (select auth.uid())) and (kind = 'routine'::text) and (publica = false)
          and public.nx_has_addon('bib'));

-- ---------- 2. Límite de intentos en el acceso de atletas ----------
create table if not exists public.client_login_fail (
  usr text primary key,
  n int not null default 0,
  since timestamptz not null default now()
);
alter table public.client_login_fail enable row level security;
revoke all on public.client_login_fail from public, anon, authenticated;

create or replace function public.nx_login_check(p_u text) returns void
language plpgsql security definer set search_path = public as $$
declare r record;
begin
  select * into r from client_login_fail where usr = lower(coalesce(p_u, ''));
  if found and r.n >= 8 and r.since > now() - interval '15 minutes' then
    raise exception 'Demasiados intentos. Espera 15 minutos y vuelve a probar.' using errcode = 'P0001';
  end if;
end $$;

create or replace function public.nx_login_note(p_u text, p_ok boolean) returns void
language plpgsql security definer set search_path = public as $$
declare k text := lower(coalesce(p_u, ''));
begin
  if p_ok then
    delete from client_login_fail where usr = k;
    return;
  end if;
  insert into client_login_fail(usr, n, since) values (k, 1, now())
  on conflict (usr) do update
    set n = case when client_login_fail.since < now() - interval '15 minutes' then 1 else client_login_fail.n + 1 end,
        since = case when client_login_fail.since < now() - interval '15 minutes' then now() else client_login_fail.since end;
  delete from client_login_fail where since < now() - interval '1 day';
end $$;
revoke all on function public.nx_login_check(text), public.nx_login_note(text, boolean) from public, anon, authenticated;

-- Las funciones originales pasan a *_raw (sin permiso para el navegador) y las envuelve el límite.
do $$ begin
  if to_regprocedure('public.client_login_raw(text,text)') is null then
    alter function public.client_login(text, text) rename to client_login_raw;
  end if;
  if to_regprocedure('public.client_gate_raw(text,text)') is null then
    alter function public.client_gate(text, text) rename to client_gate_raw;
  end if;
end $$;
revoke all on function public.client_login_raw(text, text), public.client_gate_raw(text, text) from public, anon, authenticated;

create or replace function public.client_login(p_u text, p_p text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare r text;
begin
  perform public.nx_login_check(p_u);
  r := public.client_login_raw(p_u, p_p);
  perform public.nx_login_note(p_u, r is not null);
  return r;
end $$;

create or replace function public.client_gate(p_u text, p_p text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare r jsonb;
begin
  perform public.nx_login_check(p_u);
  r := public.client_gate_raw(p_u, p_p);
  perform public.nx_login_note(p_u, r is not null);
  return r;
end $$;
revoke all on function public.client_login(text, text), public.client_gate(text, text) from public;
grant execute on function public.client_login(text, text), public.client_gate(text, text) to anon, authenticated;

-- ---------- 3. El entrenador no escribe premium ni datos de Stripe de un atleta ----------
create or replace function public.clients_protect_billing() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' and coalesce(current_setting('nx.admin', true), '') <> '1' then
    if tg_op = 'INSERT' then
      new.premium := false; new.premium_sub_id := null; new.stripe_customer_id := null; new.stripe_subscription_id := null;
    else
      new.premium := old.premium; new.premium_sub_id := old.premium_sub_id;
      new.stripe_customer_id := old.stripe_customer_id; new.stripe_subscription_id := old.stripe_subscription_id;
    end if;
  end if;
  return new;
end $$;
drop trigger if exists clients_protect_billing_trg on public.clients;
create trigger clients_protect_billing_trg before insert or update on public.clients
  for each row execute function public.clients_protect_billing();
