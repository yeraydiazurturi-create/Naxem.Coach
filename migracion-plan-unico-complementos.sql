-- ============================================================================
-- v183 · Plan único (gratis hasta 10 clientes, +2,49 €/mes por cliente extra) y complementos de pago
-- Proyecto Supabase: jkwhysytxypajunivqmc
--
-- NO está aplicada: se pega en el editor SQL de Supabase cuando Yeray lo apruebe, JUNTO con la
-- publicación de index.html y el despliegue de coach-billing.ts (los tres van a la vez).
--
-- Qué hace
--   1. Sustituye los tres tramos (Inicio · Crece · Pro) por UN plan «nexum»: gratis hasta `incl` clientes
--      y `extra` € al mes (sin IVA) por cada cliente de más. Ya no hay tope de clientes.
--   2. Complementos de pago: nutrición (nut), herramientas (herr) y biblioteca personal (bib).
--      La biblioteca común de Nexum sigue siendo gratis. Precios en app_config `complementos`.
--   3. coaches.addons (complementos elegidos por el entrenador), protegido en la base de datos:
--      solo se cambia con coach_set_addons().
--   4. client_addons(): el atleta con entrenador lee los complementos activos de su entrenador.
--   5. clients_cap(): sin tope; con los cobros encendidos, el cliente nº 11 en adelante exige suscripción.
--   6. admin_set_pricing(): guarda plan y complementos (admin_do no se toca).
--   7. Los entrenadores con un plan antiguo y sin suscripción en marcha pasan al plan único.
--
-- Idempotente: se puede ejecutar más de una vez.
-- PRECIOS DE LOS COMPLEMENTOS: 9,90 € es un valor provisional (Yeray aún no ha fijado el precio). Se cambia
-- desde Administración → Planes (o editando aquí antes de aplicar).
-- ============================================================================

-- ---------- 1. Plan único y complementos (configuración) ----------
insert into app_config(key, value) values
  ('coach_tiers', '[{"key":"nexum","nombre":"Nexum","max":null,"mensual":0,"anual":0,"incl":10,"extra":2.49}]'::jsonb)
on conflict (key) do update set value = excluded.value;

insert into app_config(key, value) values
  ('complementos', '{"nut":{"nombre":"Nutrición","mensual":9.9},"herr":{"nombre":"Herramientas","mensual":9.9},"bib":{"nombre":"Mi biblioteca","mensual":9.9}}'::jsonb)
on conflict (key) do nothing;

alter table public.coaches drop constraint if exists coaches_plan_chk;
alter table public.coaches add constraint coaches_plan_chk
  check (plan is null or plan = any (array['nexum','inicio','crece','pro','mensual','semestral','fundador']));

-- ---------- 2. Complementos elegidos por el entrenador ----------
alter table public.coaches add column if not exists addons text[] not null default '{}';

-- El navegador no puede escribir addons directamente (solo coach_set_addons, service_role o administración)
create or replace function public.coaches_protect_addons() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' and coalesce(current_setting('nx.admin', true), '') <> '1' then
    if tg_op = 'INSERT' then new.addons := '{}'; else new.addons := old.addons; end if;
  end if;
  return new;
end $$;
drop trigger if exists coaches_protect_addons on public.coaches;
create trigger coaches_protect_addons before insert or update on public.coaches
  for each row execute function public.coaches_protect_addons();

create or replace function public.coach_set_addons(p_keys text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_cfg jsonb; k text; v_ok text[] := '{}';
begin
  if not exists (select 1 from coaches where id = auth.uid()) then raise exception 'No eres entrenador'; end if;
  select value into v_cfg from app_config where key = 'complementos';
  foreach k in array coalesce(p_keys, '{}') loop
    if k not in ('nut', 'herr', 'bib') or (v_cfg is not null and not (v_cfg ? k)) then raise exception 'Complemento no válido'; end if;
    if not (k = any (v_ok)) then v_ok := v_ok || k; end if;
  end loop;
  perform set_config('nx.admin', '1', true);
  update coaches set addons = v_ok where id = auth.uid();
  return jsonb_build_object('addons', to_jsonb(v_ok));
end $$;
revoke all on function public.coach_set_addons(text[]) from public, anon;
grant execute on function public.coach_set_addons(text[]) to authenticated;

-- Complementos EFECTIVOS de un entrenador: los elegidos, y con los cobros encendidos solo si su suscripción está en marcha
create or replace function public.nx_coach_addons(p_coach uuid) returns text[]
language sql stable security definer set search_path = public as $$
  select case
    when coalesce((select (value)::text::boolean from app_config where key = 'cobro_entrenadores'), false) = false then c.addons
    when coalesce(c.sub_estado, '') in ('active', 'trialing', 'gratis', 'past_due') then c.addons
    else '{}'::text[] end
  from coaches c where c.id = p_coach
$$;
revoke all on function public.nx_coach_addons(uuid) from public, anon, authenticated;

-- El atleta con entrenador consulta los complementos de su entrenador (para mostrar u ocultar Nutrición y Herramientas)
create or replace function public.client_addons(p_u text, p_p text) returns jsonb
language plpgsql stable security definer set search_path = public, extensions as $$
declare c record;
begin
  select * into c from public.clients where lower(usr) = lower(p_u) and pwd = crypt(p_p, pwd) limit 1;
  if not found then return null; end if;
  if coalesce(c.coach_id, c.coach) is null then return null; end if;
  return to_jsonb(coalesce(public.nx_coach_addons(coalesce(c.coach_id, c.coach)), '{}'::text[]));
end $$;
grant execute on function public.client_addons(text, text) to anon, authenticated;

-- ---------- 3. Sin tope de clientes; el 11.º cliente exige suscripción cuando los cobros están encendidos ----------
create or replace function public.clients_cap() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_coach uuid := coalesce(new.coach_id, new.coach); v_n int; v_incl int; v_cobro boolean; c record; t jsonb;
begin
  if v_coach is null then return new; end if;
  if tg_op = 'UPDATE' and coalesce(old.coach_id, old.coach) is not distinct from v_coach then return new; end if;
  if coalesce(auth.role(), '') = 'service_role' or coalesce(current_setting('nx.admin', true), '') = '1' then return new; end if;
  select * into c from coaches where id = v_coach;
  if not found then return new; end if;
  t := coalesce(public.nx_tier(c.plan), public.nx_tiers() -> 0);
  v_incl := nullif(t->>'incl', '')::int;
  if v_incl is null then return new; end if;
  select coalesce((value)::text::boolean, false) into v_cobro from app_config where key = 'cobro_entrenadores';
  if not coalesce(v_cobro, false) then return new; end if;
  select count(*) into v_n from clients where (coach = v_coach or coach_id = v_coach) and id <> new.id;
  if v_n >= v_incl and coalesce(c.sub_estado, '') not in ('active', 'trialing', 'gratis', 'past_due') then
    raise exception 'PAGO_REQUERIDO:%', v_incl using errcode = 'P0001';
  end if;
  return new;
end $$;

-- ---------- 4. Guardar plan y complementos desde Administración ----------
create or replace function public.admin_set_pricing(p_tiers jsonb, p_complementos jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t jsonb; k text; v jsonb;
begin
  if not public.is_admin() then raise exception 'No permitido'; end if;
  if jsonb_typeof(p_tiers) is distinct from 'array' or jsonb_array_length(p_tiers) <> 1 then raise exception 'Debe haber un único plan'; end if;
  t := p_tiers -> 0;
  if coalesce(t->>'key', '') <> 'nexum' then raise exception 'Plan no válido'; end if;
  if coalesce(t->>'nombre', '') = '' or length(t->>'nombre') > 20 then raise exception 'Nombre de plan no válido'; end if;
  if jsonb_typeof(t->'incl') is distinct from 'number' or (t->>'incl')::numeric < 1 or (t->>'incl')::numeric > 1000 or (t->>'incl')::numeric <> floor((t->>'incl')::numeric) then
    raise exception 'Los clientes gratis deben ser un entero entre 1 y 1000'; end if;
  if jsonb_typeof(t->'extra') is distinct from 'number' or (t->>'extra')::numeric < 0 or (t->>'extra')::numeric > 100 then
    raise exception 'El precio por cliente extra debe estar entre 0 y 100 €'; end if;
  if jsonb_typeof(p_complementos) is distinct from 'object' then raise exception 'Complementos no válidos'; end if;
  for k, v in select * from jsonb_each(p_complementos) loop
    if k not in ('nut', 'herr', 'bib') then raise exception 'Complemento no válido'; end if;
    if jsonb_typeof(v->'mensual') is distinct from 'number' or (v->>'mensual')::numeric < 0 or (v->>'mensual')::numeric > 1000 then
      raise exception 'El precio de un complemento debe estar entre 0 y 1000 €'; end if;
  end loop;
  insert into app_config(key, value) values ('coach_tiers', jsonb_build_array(jsonb_build_object(
      'key', 'nexum', 'nombre', t->>'nombre', 'max', null, 'mensual', 0, 'anual', 0, 'incl', (t->>'incl')::int, 'extra', (t->>'extra')::numeric)))
    on conflict (key) do update set value = excluded.value;
  insert into app_config(key, value) values ('complementos', p_complementos)
    on conflict (key) do update set value = excluded.value;
  insert into admin_log(admin, action, target, detail) values ((select auth.uid()), 'pricing', 'config:complementos', jsonb_build_object('tiers', p_tiers, 'complementos', p_complementos));
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.admin_set_pricing(jsonb, jsonb) from public, anon;
grant execute on function public.admin_set_pricing(jsonb, jsonb) to authenticated;

-- ---------- 5. Entrenadores con un plan antiguo ----------
-- Los que NO tienen suscripción de Stripe en marcha pasan al plan único. Los que SÍ la tienen se dejan como están
-- (hay que cambiarles la suscripción a mano en Stripe) y se avisa aquí.
do $$
declare n_mig int; n_live int;
begin
  perform set_config('nx.admin', '1', true);
  update coaches set plan = 'nexum', plan_precio = 0, plan_meses = 1, plan_desde = coalesce(plan_desde, current_date)
   where plan in ('inicio', 'crece', 'pro') and coalesce(sub_estado, '') not in ('active', 'trialing', 'past_due');
  get diagnostics n_mig = row_count;
  select count(*) into n_live from coaches where plan in ('inicio', 'crece', 'pro') and coalesce(sub_estado, '') in ('active', 'trialing', 'past_due');
  raise notice 'Entrenadores pasados al plan único: %. Con suscripción antigua en marcha (revisar en Stripe): %', n_mig, n_live;
end $$;
