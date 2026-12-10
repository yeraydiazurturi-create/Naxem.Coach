-- Resumen geográfico de atletas (NO aplicada todavía). No cambia tablas: lee el perfil que ya guarda la app
-- (clients.data->'prof'->>'pais' | 'prov' | 'loc'), solo para administradores, y devuelve datos agrupados.
-- Privacidad: los países y provincias con menos de p_min atletas se juntan en «Otras provincias de España» / «Otros países».
-- Si, aun juntados, esos grupos suman menos de p_min, no se muestran.
create or replace function public.admin_geo_summary(p_min int default 3) returns jsonb
language plpgsql security definer set search_path = public as $f$
declare m int := greatest(coalesce(p_min,3), 2); tot int; con int; g jsonb;
begin
  if not is_admin() then raise exception 'No permitido'; end if;
  select count(*) into tot from clients;
  with b as (
    select case when data->'prof'->>'pais' = 'ES' then 'ES:' || coalesce(nullif(data->'prof'->>'prov',''), '')
                else 'P:' || (data->'prof'->>'pais') end as k
    from clients where coalesce(data->'prof'->>'pais','') <> ''),
  c as (select k, count(*)::int n from b group by k),
  agr as (
    select k, n from c where n >= m
    union all select 'ES:*', sum(n)::int from c where n < m and k like 'ES:%' and k <> 'ES:' having sum(n) >= m
    union all select 'P:*', sum(n)::int from c where n < m and k like 'P:%' having sum(n) >= m)
  select coalesce(jsonb_agg(jsonb_build_object('k', k, 'n', n)), '[]'::jsonb) into g from agr;
  select count(*) into con from clients where coalesce(data->'prof'->>'pais','') <> '';
  return jsonb_build_object('total', tot, 'con_ubicacion', con, 'minimo', m, 'grupos', g);
end $f$;
revoke all on function public.admin_geo_summary(int) from public, anon;
grant execute on function public.admin_geo_summary(int) to authenticated;
