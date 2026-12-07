-- Nexum · v129 · Protocolo de tests editable por cada entrenador
-- Ejecutar una vez en Supabase (SQL Editor). Es seguro repetirlo.

-- 1) El protocolo de cada entrenador (null = usa el Protocolo Test Nexum predeterminado)
alter table public.coaches add column if not exists protocolo jsonb;

-- 2) El atleta lee el protocolo de su entrenador (mismo acceso por usuario y contraseña que client_gate)
create or replace function public.client_protocolo(p_u text, p_p text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare c record;
begin
  select * into c from public.clients where lower(usr) = lower(p_u) and pwd = crypt(p_p, pwd) limit 1;
  if not found then return null; end if;
  return (select k.protocolo from public.coaches k where k.id = c.coach_id);
end $$;
grant execute on function public.client_protocolo(text, text) to anon, authenticated;
