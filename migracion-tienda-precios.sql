-- ============================================================================
-- v184 · Tienda: precios editables por el administrador e interruptor de compra
-- Proyecto Supabase: jkwhysytxypajunivqmc
--
-- NO está aplicada: se pega en el editor SQL de Supabase cuando Yeray lo apruebe.
-- Requiere antes migracion-plan-unico-complementos.sql (PR 50): usa admin_set_pricing() y app_config.
--
-- Qué hace
--   1. app_config.tienda = {"compra": false, "video_lib": 19.99, "premium": 4.99}
--      (los precios de plan y complementos siguen en coach_tiers y complementos).
--   2. admin_set_tienda(p): solo administradores; valida y guarda esos tres valores.
--
-- «compra» nace APAGADO: hasta que el administrador lo encienda, la tienda no permite comprar.
-- Idempotente: se puede ejecutar más de una vez.
-- ============================================================================

insert into app_config(key, value) values
  ('tienda', '{"compra": false, "video_lib": 19.99, "premium": 4.99}'::jsonb)
on conflict (key) do nothing;

create or replace function public.admin_set_tienda(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_prev jsonb; v_new jsonb;
begin
  if not public.is_admin() then raise exception 'No permitido'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'Datos no válidos'; end if;
  if jsonb_typeof(p->'compra') is distinct from 'boolean' then raise exception 'El interruptor de compra debe ser sí o no'; end if;
  if jsonb_typeof(p->'video_lib') is distinct from 'number' or (p->>'video_lib')::numeric < 0 or (p->>'video_lib')::numeric > 1000 then
    raise exception 'El precio de la biblioteca de vídeos debe estar entre 0 y 1000 €'; end if;
  if jsonb_typeof(p->'premium') is distinct from 'number' or (p->>'premium')::numeric < 0 or (p->>'premium')::numeric > 1000 then
    raise exception 'El precio de Premium debe estar entre 0 y 1000 €'; end if;
  select value into v_prev from app_config where key = 'tienda';
  v_new := jsonb_build_object('compra', (p->>'compra')::boolean, 'video_lib', (p->>'video_lib')::numeric, 'premium', (p->>'premium')::numeric);
  insert into app_config(key, value) values ('tienda', v_new) on conflict (key) do update set value = excluded.value;
  insert into admin_log(admin, action, target, detail) values ((select auth.uid()), 'tienda', 'config:tienda', jsonb_build_object('antes', v_prev, 'despues', v_new));
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.admin_set_tienda(jsonb) from public, anon;
grant execute on function public.admin_set_tienda(jsonb) to authenticated;
