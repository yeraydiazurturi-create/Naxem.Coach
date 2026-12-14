-- Nexum · Ficha de entrenador (vista entre entrenadores)
-- NO APLICADO. Yeray lo pega en el editor SQL de Supabase cuando decida publicar la ficha.
-- Solo lectura: no crea tablas ni columnas. Devuelve únicamente cifras agregadas (sin nombres ni datos de atletas).
-- Lo puede llamar el personal de Nexum (entrenadores, nutricionistas y administración), nunca un atleta ni un usuario sin sesión.

create or replace function public.coach_ficha(p_id uuid)
returns jsonb
language plpgsql stable security definer set search_path to 'public', 'pg_temp' as $$
declare
  v_ini timestamptz;
  v_act int; v_con int; v_ses int; v_30 int; v_r int; v_s int; v_n int; v_mej jsonb;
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

  -- Mejora de sus atletas por ámbito (tests de Nexum: S.tests = data.tests[id] = [{d,v,r?}]).
  -- Por atleta y test: primer registro frente al último, con al menos 14 días entre ambos. Fuerza con repeticiones se pasa a 1RM (Epley, aproximado).
  -- Por atleta y ámbito: media de sus tests. Por ámbito: MEDIANA entre atletas, y cuántos mejoraron. Solo se publica un ámbito con 3 atletas o más.
  with m(id, amb, dir) as (values
    ('s10','velocidad','min'),('s40','velocidad','min'),('t5105','velocidad','min'),
    ('sj','salto','max'),('cmj','salto','max'),('cmja','salto','max'),('dj','salto','max'),('depj','salto','max'),
    ('pb','fuerza','max'),('ss','fuerza','max'),('dom','fuerza','max'),('doml','fuerza','max'),('pmh','fuerza','max'),('hip','fuerza','max'),
    ('r2','resistencia','min'),('r5','resistencia','min'),('coo','resistencia','max'),
    ('mo1','movilidad','max'),('mo2','movilidad','max'),('mo3','movilidad','max')),
  e as (
    select c.id cid, m.id tid, m.amb, m.dir, x->>'d' d,
           case when coalesce(nullif(regexp_replace(coalesce(x->>'r',''),'\D','','g'),'')::int,0) > 1 and m.amb = 'fuerza' and m.id not in ('dom')
                then (x->>'v')::numeric * (1 + nullif(regexp_replace(coalesce(x->>'r',''),'\D','','g'),'')::int / 30.0) else (x->>'v')::numeric end v
      from clients c
      join m on jsonb_typeof(c.data->'tests'->m.id) = 'array'
      cross join lateral jsonb_array_elements(c.data->'tests'->m.id) x
     where c.coach = p_id and coalesce(x->>'d','') ~ '^\d{4}-\d{2}-\d{2}$' and coalesce(x->>'v','') ~ '^-?\d+(\.\d+)?$'),
  ft as (
    select cid, tid, amb, dir,
           (array_agg(v order by d asc))[1] v0, (array_agg(v order by d desc))[1] v1,
           min(d) d0, max(d) d1
      from e group by cid, tid, amb, dir),
  pt as (
    select cid, amb,
           case when dir = 'max' then (v1 - v0) / v0 * 100 else (v0 - v1) / v0 * 100 end pct
      from ft where v0 > 0 and d1::date - d0::date >= 14),
  pa as (select cid, amb, avg(pct) pct from pt group by cid, amb),
  pm as (select amb, count(*) n, percentile_cont(0.5) within group (order by pct) med,
                count(*) filter (where pct > 0) mej from pa group by amb having count(*) >= 3)
  select coalesce(jsonb_object_agg(amb, jsonb_build_object('n', n, 'mediana', round(med::numeric, 1), 'mejoraron', mej)), '{}'::jsonb)
    into v_mej from pm;

  return jsonb_build_object('desde', v_ini, 'atletas', v_act, 'con_entrenos', v_con,
    'entrenos', v_ses, 'entrenos_30d', v_30, 'records', v_r, 'rachas', v_s, 'niveles', v_n, 'mejora', v_mej);
end $$;

revoke all on function public.coach_ficha(uuid) from public, anon;
grant execute on function public.coach_ficha(uuid) to authenticated;
