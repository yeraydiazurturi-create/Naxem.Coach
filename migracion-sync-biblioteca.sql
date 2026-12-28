-- Nexum · Sincronizar con los clientes los cambios de un ejercicio de la biblioteca
-- Al editar un ejercicio (común o de un entrenador) cambian solos, en las sesiones SIN HACER de los clientes:
--   · nombre y vídeo (siempre) · material y observaciones (solo si el cliente no los había personalizado)
-- No toca el historial (sesiones hechas) ni series, reps, carga o descanso. Casa por ex.lib (id de biblioteca)
-- o, en copias antiguas, por el nombre anterior. Ejercicio común → clientes de todos los entrenadores;
-- ejercicio de un entrenador → solo sus clientes (clients.coach_id).
-- Pégalo entero en el editor SQL de Supabase. Se puede repetir sin problema. Para quitarlo:
--   drop trigger if exists library_sync_ex on public.library;

create or replace function public.nx_patch_ex(e jsonb, o_id text, o_name text, o_d jsonb, n_name text, n_d jsonb)
returns jsonb language plpgsql immutable set search_path=public as $$
declare r jsonb := e; k text;
begin
  if jsonb_typeof(e) <> 'object' then return e; end if;
  if not (coalesce((e->>'lib') = o_id, false) or ((e->>'lib') is null and lower(btrim(coalesce(e->>'name',''))) = lower(btrim(o_name)))) then
    return e;
  end if;
  r := r || jsonb_build_object('lib', o_id, 'name', n_name, 'video', coalesce(n_d->>'video',''));
  foreach k in array array['material','obs'] loop
    if coalesce(e->>k,'') = coalesce(o_d->>k,'') then
      r := r || jsonb_build_object(k, coalesce(n_d->>k,''));
    end if;
  end loop;
  return r;
end $$;

create or replace function public.library_sync_ex_trg() returns trigger
language plpgsql security definer set search_path=public, extensions as $$
begin
  if new.kind is distinct from 'exercise' then return new; end if;
  if new.name is not distinct from old.name
     and coalesce(new.data->>'video','') = coalesce(old.data->>'video','')
     and coalesce(new.data->>'material','') = coalesce(old.data->>'material','')
     and coalesce(new.data->>'obs','') = coalesce(old.data->>'obs','') then
    return new;
  end if;
  update public.clients c set
    data = jsonb_set(c.data, '{sessions}', (
      select coalesce(jsonb_agg(
        case when jsonb_typeof(s) <> 'object' or jsonb_typeof(s->'ex') <> 'array' or coalesce((s->>'done')::boolean,false) then s
        else jsonb_set(s, '{ex}', (
          select coalesce(jsonb_agg(public.nx_patch_ex(x, new.id::text, old.name, old.data, new.name, new.data) order by xo), '[]'::jsonb)
          from jsonb_array_elements(s->'ex') with ordinality ex(x, xo))) end
        order by so), '[]'::jsonb)
      from jsonb_array_elements(c.data->'sessions') with ordinality ss(s, so))),
    rev = coalesce(c.rev,0) + 1,
    updated_at = now()
  where jsonb_typeof(c.data->'sessions') = 'array'
    and (new.coach is null or c.coach_id = new.coach)
    and (position(lower(old.name) in lower(c.data::text)) > 0 or position('"lib": "'||new.id::text||'"' in c.data::text) > 0);
  return new;
end $$;

drop trigger if exists library_sync_ex on public.library;
create trigger library_sync_ex after update on public.library
  for each row execute function public.library_sync_ex_trg();
