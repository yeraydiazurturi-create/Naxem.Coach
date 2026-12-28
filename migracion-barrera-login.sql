-- Barrera entre atletas y entrenadores (28 dic 2026)
-- Los entrenadores entran con correo (Supabase Auth); los atletas con un usuario SIN @ (tabla clients).
-- Ejecutar en el editor SQL de Supabase. Es idempotente. Hoy ningún atleta tiene @ en su usuario (comprobado: 0 de 8).

-- 1) Ningún atleta puede tener @ en su usuario: así un correo nunca sirve como usuario de atleta.
alter table public.clients drop constraint if exists clients_usr_sin_arroba;
alter table public.clients add constraint clients_usr_sin_arroba check (usr !~ '@');

-- 2) El login de atleta rechaza de entrada cualquier usuario con @ (no cuenta como intento fallido ni toca la base).
create or replace function public.client_login(p_u text, p_p text)
 returns text
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
declare r text;
begin
  if position('@' in coalesce(p_u, '')) > 0 then
    return null;
  end if;
  perform public.nx_login_check(p_u);
  r := public.client_login_raw(p_u, p_p);
  perform public.nx_login_note(p_u, r is not null);
  return r;
end $function$;
