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

-- ============================================================================
-- Parte B · Abuso de archivos y de correo (añadida el 22 dic 2026)
--   4. Almacenamiento «welcome» (público): solo imágenes y vídeos, máx. 50 MB.
--   5. Almacenamiento «chat» (los atletas suben sin sesión de Supabase, así que NO se puede exigir login
--      sin romper su chat): se limita el nombre del archivo a la forma que genera la app (sin carpetas)
--      y los tipos a imagen (sin SVG), audio y vídeo. Sigue siendo posible subir sin cuenta; se cierra del
--      todo con la llave por dispositivo del PR 6.
--   6. Correo: tope diario por entrenador (la función send-email.ts debe desplegarse con el cambio).
-- ============================================================================

-- ---------- 4. welcome ----------
update storage.buckets
   set file_size_limit = 52428800,
       allowed_mime_types = array['image/*', 'video/*']
 where id = 'welcome';

-- ---------- 5. chat ----------
update storage.buckets
   set allowed_mime_types = array['audio/*', 'video/*', 'image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic', 'image/heif', 'image/avif']
 where id = 'chat';

drop policy if exists chat_up on storage.objects;
create policy chat_up on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'chat' and name ~ '^[0-9]{10,14}_[a-z0-9]{1,16}\.[a-z0-9+-]{1,12}$');

-- ---------- 6. Tope diario de correos por entrenador ----------
create table if not exists public.email_quota (
  owner uuid not null,
  day date not null default current_date,
  n int not null default 0,
  primary key (owner, day)
);
alter table public.email_quota enable row level security;
revoke all on public.email_quota from public, anon, authenticated;

-- Reserva p_n envíos del día; devuelve false (y no reserva nada) si superaría p_max.
create or replace function public.nx_mail_take(p_owner uuid, p_n int, p_max int) returns boolean
language plpgsql security definer set search_path = public as $$
declare v int;
begin
  insert into email_quota(owner, day, n) values (p_owner, current_date, 0) on conflict do nothing;
  update email_quota set n = n + p_n where owner = p_owner and day = current_date and n + p_n <= p_max returning n into v;
  delete from email_quota where day < current_date - 7;
  return v is not null;
end $$;
revoke all on function public.nx_mail_take(uuid, int, int) from public, anon, authenticated;
grant execute on function public.nx_mail_take(uuid, int, int) to service_role;

-- ============================================================================
-- Parte C · Una sola prueba de 14 días por correo (añadida el 22 dic 2026)
--   Hasta ahora: borrar la cuenta y volver a registrarse con el mismo correo (o con alias como
--   nombre+1@gmail.com o n.o.m.b.r.e@gmail.com) daba otra prueba. Ahora la prueba se concede una sola
--   vez por correo normalizado; la segunda vez el entrenador entra sin prueba (prueba_hasta = ahora).
--   NO frena a quien use un correo totalmente distinto: para eso hace falta tarjeta (la prueba que
--   aplaza el primer cobro ya sale de Stripe Checkout) o activar los cobros.
-- ============================================================================
create table if not exists public.trial_used (
  email_key text primary key,
  at timestamptz not null default now()
);
alter table public.trial_used enable row level security;
revoke all on public.trial_used from public, anon, authenticated;

create or replace function public.nx_email_key(p_email text) returns text
language plpgsql immutable as $$
declare e text := lower(trim(coalesce(p_email, ''))); l text; d text;
begin
  if position('@' in e) = 0 then return e; end if;
  l := split_part(e, '@', 1); d := split_part(e, '@', 2);
  l := split_part(l, '+', 1);
  if d in ('gmail.com', 'googlemail.com') then l := replace(l, '.', ''); d := 'gmail.com'; end if;
  return l || '@' || d;
end $$;

create or replace function public.coaches_one_trial() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text; n int;
begin
  if coalesce(auth.role(), '') = 'service_role' or coalesce(current_setting('nx.admin', true), '') = '1' then return new; end if;
  select public.nx_email_key(email) into k from auth.users where id = new.id;
  if k is null or k = '' then return new; end if;
  insert into trial_used(email_key) values (k) on conflict do nothing;
  get diagnostics n = row_count;
  if n = 0 then new.prueba_hasta := now(); end if;  -- ya disfrutó su prueba
  return new;
end $$;
drop trigger if exists coaches_zz_one_trial on public.coaches;
create trigger coaches_zz_one_trial before insert on public.coaches
  for each row execute function public.coaches_one_trial();
-- (el nombre empieza por «zz» para que se ejecute DESPUÉS de coaches_protect_stripe, que fija prueba_hasta)

-- Los entrenadores que ya existen cuentan como que ya usaron su prueba
insert into public.trial_used(email_key)
  select public.nx_email_key(u.email) from public.coaches c join auth.users u on u.id = c.id
  where u.email is not null
on conflict do nothing;
