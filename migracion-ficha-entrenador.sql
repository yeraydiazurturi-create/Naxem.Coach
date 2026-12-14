-- Nexum · Ficha de entrenador (vista entre entrenadores)
-- NO APLICADO. Yeray lo pega en el editor SQL de Supabase cuando decida publicar la ficha.
-- Solo lectura: no crea tablas ni columnas. Devuelve únicamente cifras agregadas (sin nombres ni datos de atletas).
-- Lo puede llamar el personal de Nexum (entrenadores, nutricionistas y administración), nunca un atleta ni un usuario sin sesión.

create or replace function public.coach_ficha(p_id uuid)
returns jsonb
language plpgsql stable security definer set search_path to 'public', 'pg_temp' as $$
declare
  v_ini timestamptz;
  v_act int; v_con int; v_ses int; v_30 int; v_r int; v_s int; v_n int;
  v_d30 text := to_char((now() at time zone 'Europe/Madrid')::date - 30, 'YYYY-MM-DD');
begin
  if not (is_staff() or is_nutri()) then return null; end if;
  select co.created_at into v_ini from coaches co where co.id = p_id and not coalesce(co.suspendido,false);
  if not found then return null; end if;

  select count(*) filter (where not coalesce(c.suspendido,false)),
         count(*) filter (where cl_done(c.data) > 0),
         coalesce(sum(cl_done(c.data)),0)
    into v_act, v_con, v_ses
    from clients c where c.coach = p_id;

  select count(*) into v_30
    from clients c, jsonb_array_elements(jarr(c.data->'sessions')) s
   where c.coach = p_id and s->>'done' = 'true' and coalesce(s->>'date','') >= v_d30;

  -- Logros que sus atletas ya guardan en su perfil (data.logros): t = r récord, s racha, n subida de nivel
  select count(*) filter (where l->>'t' = 'r'),
         count(*) filter (where l->>'t' = 's'),
         count(*) filter (where l->>'t' = 'n')
    into v_r, v_s, v_n
    from clients c, jsonb_array_elements(jarr(c.data->'logros')) l
   where c.coach = p_id;

  return jsonb_build_object('desde', v_ini, 'atletas', v_act, 'con_entrenos', v_con,
    'entrenos', v_ses, 'entrenos_30d', v_30, 'records', v_r, 'rachas', v_s, 'niveles', v_n);
end $$;

revoke all on function public.coach_ficha(uuid) from public, anon;
grant execute on function public.coach_ficha(uuid) to authenticated;
