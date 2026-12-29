-- Complementos de regalo: por cada atleta que trae el entrenador se desbloquea un complemento,
-- del más barato al más caro (según app_config.complementos). Tope: todos los complementos.
-- No se factura: va en coaches.addons_regalo, aparte de coaches.addons (los que paga).
begin;
alter table public.coaches add column if not exists addons_regalo text[] not null default '{}';

create or replace function public.nx_regalo_calc(p_coach uuid) returns text[]
language sql stable security definer set search_path to 'public' as $$
  with n as (select count(*)::int n from clients where coalesce(coach_id, coach) = p_coach and coalesce(suspendido,false) = false),
  ord as (
    select k, row_number() over (order by (v->>'mensual')::numeric, k) rn
    from app_config, jsonb_each(value) e(k, v)
    where key = 'complementos' and k in ('nut','hfv','hrs','rnk','cpo','log','vid')
  )
  select coalesce(array_agg(k order by rn), '{}'::text[]) from ord, n where rn <= n.n
$$;

create or replace function public.nx_regalo_sync(p_coach uuid) returns void
language plpgsql security definer set search_path to 'public' as $$
begin
  if p_coach is null then return; end if;
  perform set_config('nx.admin','1',true);
  update coaches set addons_regalo = public.nx_regalo_calc(p_coach) where id = p_coach and addons_regalo is distinct from public.nx_regalo_calc(p_coach);
end $$;

create or replace function public.clients_regalo_trg() returns trigger
language plpgsql security definer set search_path to 'public' as $$
begin
  if tg_op in ('UPDATE','DELETE') then perform public.nx_regalo_sync(coalesce(old.coach_id, old.coach)); end if;
  if tg_op in ('UPDATE','INSERT') then perform public.nx_regalo_sync(coalesce(new.coach_id, new.coach)); end if;
  return null;
end $$;
drop trigger if exists clients_regalo on public.clients;
create trigger clients_regalo after insert or delete or update of coach_id, coach, suspendido on public.clients
  for each row execute function public.clients_regalo_trg();

-- el entrenador no puede escribir su regalo
create or replace function public.coaches_protect_addons() returns trigger
language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' and coalesce(current_setting('nx.admin', true), '') <> '1' then
    if tg_op = 'INSERT' then new.addons := '{}'; new.addons_regalo := '{}'; else new.addons := old.addons; new.addons_regalo := old.addons_regalo; end if;
  end if;
  return new;
end $$;

-- los atletas ven los complementos pagados (si la suscripción está viva) y siempre los regalados
create or replace function public.nx_coach_addons(p_coach uuid) returns text[]
language sql stable security definer set search_path to 'public' as $$
  select (select array(select distinct x from unnest(
    case
      when coalesce((select (value)::text::boolean from app_config where key = 'cobro_entrenadores'), false) = false then c.addons
      when coalesce(c.sub_estado, '') in ('active','trialing','gratis','past_due') then c.addons
      else '{}'::text[] end || coalesce(c.addons_regalo,'{}'::text[]) ) x))
  from coaches c where c.id = p_coach
$$;

-- el código de invitación ya no paga dinero al invitador
update app_config set value = '0'::jsonb where key = 'ref_bono';
update promo_codes set bono = 0 where kind = 'coach';

-- calcula el regalo de los entrenadores actuales
select public.nx_regalo_sync(id) from coaches;
commit;
