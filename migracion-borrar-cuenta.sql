-- Visadus · borrado de cuenta del atleta (exigido por Apple y Google). BORRADOR: NO aplicado en producción.
-- Se pega UNA vez en el editor SQL de Supabase. Seguro repetirlo (create or replace).
-- Qué hace client_delete_account(usuario, contraseña):
--   1) comprueba la contraseña con client_login (misma protección de intentos que el acceso normal);
--   2) borra sus datos personales: chat, salud, posturas, avisos, grupos, eventos, notificaciones push y la ficha;
--   3) CONSERVA las facturas (obligación fiscal, 6 años) pero las deja sin vínculo con la ficha (client_id = null);
--   4) devuelve true. Si la contraseña es incorrecta devuelve null/false y no borra nada.
-- NO borra los archivos de Storage (fotos de postura, documentos de salud): ver nota al final.
-- Marcha atrás: drop function public.client_delete_account(text,text);   (los datos borrados NO se pueden recuperar)

create or replace function public.client_delete_account(p_u text, p_p text)
returns boolean
language plpgsql
security definer
set search_path to 'public','extensions'
as $f$
declare cid uuid;
begin
 if client_login(p_u,p_p) is null then return false; end if;
 select id into cid from clients where usr=lower(p_u);
 if cid is null then return false; end if;
 delete from chat where client_id=cid;
 delete from chat_dm_read where client_id=cid;
 delete from chat_nutri where client_id=cid;
 delete from client_group_members where client_id=cid;
 delete from client_pwd_resets where client_id=cid;
 delete from events where client_id=cid;
 delete from health_docs where client_id=cid;
 delete from health_meds where client_id=cid;
 delete from nutri_clients where client_id=cid;
 delete from posture_photos where client_id=cid;
 delete from notifs where owner=cid;
 delete from push_subs where owner=cid;
 update invoices set client_id=null where client_id=cid;
 delete from clients where id=cid;
 return true;
end $f$;

revoke all on function public.client_delete_account(text,text) from public;
grant execute on function public.client_delete_account(text,text) to anon, authenticated;

-- Nota: invoices puede tener nombre/NIF del atleta en otras columnas (se conservan por ley).
-- Pendiente de revisar antes de aplicar: archivos de Storage por atleta y que invoices.client_id admita null.
