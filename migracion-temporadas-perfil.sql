-- Nexum · Temporadas que un entrenador comparte en su perfil
-- NO APLICADO. Yeray lo pega en el editor SQL de Supabase cuando decida publicar «Temporada».
-- No crea tablas ni columnas: las temporadas se guardan en coaches.presentacion -> 'temporadas' (jsonb que ya existe y que cada entrenador
-- ya puede actualizar en su propia fila). Esta función solo LEE y devuelve las que el entrenador ha marcado como públicas
-- (t->>'pub' = 'true'). Solo la puede llamar el personal de Nexum (entrenadores, nutricionistas y administración); nunca un atleta ni un usuario sin sesión.
-- Una temporada guardada contiene el esquema (macros, mesos, microciclos, competiciones o partidos) y opcionalmente nombres de sesión; nunca nombre, salud ni contacto de atletas.
-- Las funciones que enseñan la presentación a los atletas (coach_pres) solo leen video, bio y redes, así que las temporadas no llegan a ellos.

create or replace function public.coach_temporadas(p_id uuid)
returns jsonb
language plpgsql stable security definer set search_path to 'public', 'pg_temp' as $$
declare v jsonb;
begin
  if not (is_staff() or is_nutri()) then return null; end if;
  select coalesce(jsonb_agg(t order by coalesce(t->>'savedAt','') desc), '[]'::jsonb) into v
    from coaches co
    cross join lateral jsonb_array_elements(
      case when jsonb_typeof(co.presentacion->'temporadas') = 'array' then co.presentacion->'temporadas' else '[]'::jsonb end) t
   where co.id = p_id and not coalesce(co.suspendido, false) and t->>'pub' = 'true';
  return v;
end $$;

revoke all on function public.coach_temporadas(uuid) from public, anon;
grant execute on function public.coach_temporadas(uuid) to authenticated;
