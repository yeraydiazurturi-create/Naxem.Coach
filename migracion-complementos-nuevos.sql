-- ============================================================================
-- Complementos nuevos (27 dic 2026), IVA incluido. Proyecto Supabase: jkwhysytxypajunivqmc
-- NO está aplicada: se pega en el editor SQL de Supabase cuando Yeray lo apruebe.
-- Aplicar junto con el despliegue de coach-billing.ts y el index.html del PR 66.
--
--   nut Nutrición 4,99 · hfv Zonas de FC + VAM/VO2máx 7,99 · hrs 1RM + saltos/sprints 9,99
--   rnk Ranking 1,99 · cpo Cuerpo 1,49 · log Compartir logros 0,49 · vid Videollamadas 0,99
-- «Herramientas» (herr) se parte en hfv + hrs: quien tuviera herr recibe los dos.
-- Idempotente.
-- ============================================================================
update app_config set value = '{
 "nut":{"nombre":"Nutrición","mensual":4.99},
 "hfv":{"nombre":"Zonas de FC y VAM/VO2máx","mensual":7.99},
 "hrs":{"nombre":"1RM y saltos/sprints","mensual":9.99},
 "rnk":{"nombre":"Ranking","mensual":1.99},
 "cpo":{"nombre":"Cuerpo (mapa muscular)","mensual":1.49},
 "log":{"nombre":"Compartir logros","mensual":0.49},
 "vid":{"nombre":"Videollamadas","mensual":0.99}
}'::jsonb where key = 'complementos';

select set_config('nx.admin', '1', false);
update coaches set addons = (select array(select distinct x from unnest(array_remove(addons,'herr') || array['hfv','hrs']) x))
 where 'herr' = any(addons);
select set_config('nx.admin', '', false);

create or replace function public.coach_set_addons(p_keys text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_cfg jsonb; k text; v_ok text[] := '{}';
begin
  if not exists (select 1 from coaches where id = auth.uid()) then raise exception 'No eres entrenador'; end if;
  select value into v_cfg from app_config where key = 'complementos';
  foreach k in array coalesce(p_keys, '{}') loop
    if k not in ('nut','hfv','hrs','rnk','cpo','log','vid') or (v_cfg is not null and not (v_cfg ? k)) then raise exception 'Complemento no válido'; end if;
    if not (k = any (v_ok)) then v_ok := v_ok || k; end if;
  end loop;
  perform set_config('nx.admin', '1', true);
  update coaches set addons = v_ok where id = auth.uid();
  return jsonb_build_object('addons', to_jsonb(v_ok));
end $$;
revoke all on function public.coach_set_addons(text[]) from public, anon;
grant execute on function public.coach_set_addons(text[]) to authenticated;
