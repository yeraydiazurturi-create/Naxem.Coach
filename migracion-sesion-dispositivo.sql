-- Llave de sesión revocable por dispositivo (NO aplicada todavía). Sustituye a guardar la contraseña en el móvil.
-- Orden: 1) probar en una rama de Supabase; 2) aplicar PASO A; 3) ejecutar PASO B en modo prueba (devuelve la lista); 4) PASO B real.
-- La web antigua sigue funcionando: sin PASO A guarda la contraseña como hasta ahora.

-- ===== PASO A: tabla y funciones nuevas =====
create table if not exists client_sessions(
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references clients(id) on delete cascade,
  token_hash text not null unique,
  device text,
  created_at timestamptz not null default now(),
  last_used timestamptz not null default now(),
  revoked_at timestamptz);
alter table client_sessions enable row level security;
revoke all on client_sessions from anon, authenticated;

-- ¿Vale este valor como contraseña? Contraseña real, o llave de sesión viva (90 días sin uso la caduca).
create or replace function nx_pw_ok(p_id uuid, p_hash text, p_p text) returns boolean
language plpgsql security definer set search_path=public,extensions as $f$
declare h text;
begin
  if p_p is null then return false; end if;
  if p_hash = crypt(p_p, p_hash) then return true; end if;
  if left(p_p,4) <> 'nxs.' then return false; end if;
  h := encode(digest(p_p,'sha256'),'hex');
  update client_sessions set last_used = now()
   where client_id = p_id and token_hash = h and revoked_at is null and last_used > now() - interval '90 days'
     and last_used < now() - interval '10 minutes';
  return exists(select 1 from client_sessions where client_id = p_id and token_hash = h and revoked_at is null and last_used > now() - interval '90 days');
end $f$;

create or replace function client_session_start(p_u text, p_p text, p_device text default null) returns text
language plpgsql security definer set search_path=public,extensions as $f$
declare c record; tok text;
begin
  select * into c from clients where lower(usr)=lower(p_u) and pwd=crypt(p_p,pwd) and coalesce(suspendido,false)=false limit 1;
  if not found then return null; end if;
  delete from client_sessions where client_id=c.id and (revoked_at is not null or last_used < now()-interval '90 days');
  if (select count(*) from client_sessions where client_id=c.id) >= 10 then
    delete from client_sessions where id in (select id from client_sessions where client_id=c.id order by last_used limit 1); end if;
  tok := 'nxs.' || encode(gen_random_bytes(32),'hex');
  insert into client_sessions(client_id, token_hash, device) values (c.id, encode(digest(tok,'sha256'),'hex'), left(p_device,120));
  return tok;
end $f$;

-- Cerrar esta sesión (p_all=false, usando su llave) o todas (p_all=true, con la contraseña o cualquier llave viva).
create or replace function client_session_revoke(p_u text, p_p text, p_all boolean default false) returns void
language plpgsql security definer set search_path=public,extensions as $f$
declare c record;
begin
  select * into c from clients where lower(usr)=lower(p_u) and nx_pw_ok(id,pwd,p_p) limit 1;
  if not found then return; end if;
  if p_all then update client_sessions set revoked_at=now() where client_id=c.id and revoked_at is null;
  else update client_sessions set revoked_at=now() where client_id=c.id and token_hash=encode(digest(coalesce(p_p,''),'sha256'),'hex'); end if;
end $f$;

-- Al cambiar o restablecer la contraseña, se cierran todas las sesiones guardadas.
create or replace function client_sessions_on_pwd() returns trigger language plpgsql as $f$
begin if new.pwd is distinct from old.pwd then update client_sessions set revoked_at=now() where client_id=new.id and revoked_at is null; end if; return new; end $f$;
drop trigger if exists client_sessions_on_pwd_trg on clients;
create trigger client_sessions_on_pwd_trg after update of pwd on clients for each row execute function client_sessions_on_pwd();

revoke all on function nx_pw_ok(uuid,text,text) from public, anon, authenticated;
revoke all on function client_session_start(text,text,text), client_session_revoke(text,text,boolean) from public;
grant execute on function client_session_start(text,text,text), client_session_revoke(text,text,boolean) to anon, authenticated;

-- ===== PASO B: que las funciones existentes acepten la llave como contraseña =====
-- Reescribe, dentro de public, las funciones que comparan «pwd = crypt(p_p, pwd)» para usar nx_pw_ok(id, pwd, p_p).
-- NO toca client_set_pwd (cambiar contraseña exige la real) ni las funciones client_session_*.
-- select nx_sesion_parchear(true);  -- prueba: solo lista lo que cambiaría
-- select nx_sesion_parchear(false); -- aplica
create or replace function nx_sesion_parchear(p_dry boolean default true) returns text
language plpgsql set search_path=public,extensions as $f$
declare r record; d text; n text; out text := ''; cnt int := 0;
begin
  for r in select p.oid, p.proname from pg_proc p join pg_namespace s on s.oid=p.pronamespace
           where s.nspname='public' and p.prokind='f' and pg_get_functiondef(p.oid) ~ 'crypt\(\s*p_p\s*,'
             and p.proname not in ('client_set_pwd','client_session_start','client_session_revoke','nx_pw_ok','nx_sesion_parchear') loop
    d := pg_get_functiondef(r.oid);
    -- Forma segura: sustituir la comparación entera por la función, sin dejar «= pwd» suelto.
    n := regexp_replace(d, '((?:\w+\.)?)pwd\s*=\s*crypt\(\s*p_p\s*,\s*(?:\w+\.)?pwd\s*\)', 'nx_pw_ok(\1id, \1pwd, p_p)', 'g');
    if n = d then out := out || r.proname || ': SIN CAMBIO (revisar a mano)' || E'\n'; continue; end if;
    out := out || r.proname || ': ok' || E'\n'; cnt := cnt + 1;
    if not p_dry then execute n; end if;
  end loop;
  return cnt || ' funciones' || E'\n' || out;
end $f$;
revoke all on function nx_sesion_parchear(boolean) from public, anon, authenticated;
