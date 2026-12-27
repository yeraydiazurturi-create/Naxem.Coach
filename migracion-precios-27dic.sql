-- ============================================================================
-- Precios del 27 dic 2026 (IVA incluido en todos)
-- Proyecto Supabase: jkwhysytxypajunivqmc
--
-- NO está aplicada: se pega en el editor SQL de Supabase cuando Yeray lo apruebe.
-- Aplicar a la vez que se despliega coach-billing.ts (cobra el IVA incluido) y se publica el index.html de este PR.
--
-- Qué hace
--   1. Complementos: Nutrición 4,99 €/mes y Herramientas 7,99 €/mes. «Mi biblioteca» desaparece de los complementos (es gratis).
--   2. Quita «bib» de los complementos que algún entrenador ya hubiera elegido.
--   3. Biblioteca común de vídeos: suscripción mensual del entrenador de 3,99 € (antes pago único de 19,99 €).
-- Idempotente: se puede ejecutar más de una vez.
-- ============================================================================

update app_config
   set value = '{"nut":{"nombre":"Nutrición","mensual":4.99},"herr":{"nombre":"Herramientas","mensual":7.99}}'::jsonb
 where key = 'complementos';

-- el trigger coaches_protect_addons solo deja cambiar addons al administrador
select set_config('nx.admin', '1', false);
update coaches set addons = array_remove(addons, 'bib') where 'bib' = any(addons);
select set_config('nx.admin', '', false);

update app_config
   set value = jsonb_set(value, '{video_lib}', '3.99'::jsonb)
 where key = 'tienda' and jsonb_typeof(value) = 'object';
