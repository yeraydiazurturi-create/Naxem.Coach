-- YA APLICADA en Supabase (proyecto GetNaxem) el 08/12/2026. Se guarda en el repo como registro.
-- La nutricionista puede editar toda la parte de nutrición del atleta:
-- menú (nut), recetas (rcx), fase (nfase), objetivo fijado de kcal/macros, reparto e indicaciones (nmac),
-- datos del último plan generado (nutAuto) y las preferencias de alimentación del cuestionario (com, diet, aler, nogus, coc).
-- Cualquier otro campo se rechaza. La función antigua nutri_client_save se mantiene para versiones en caché.
create or replace function public.nutri_client_patch(p_id uuid, p_patch jsonb, p_rev integer, p_qa jsonb default null)
returns integer
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v int;
  k text;
  val jsonb;
  d jsonb;
  qa jsonb;
  nm text;
  keys_ok constant text[] := array['nut','rcx','nfase','nmac','nutAuto'];
  qa_ok constant text[] := array['com','diet','aler','nogus','coc'];
begin
  if not exists (select 1 from nutri_clients where nutri_id = (select auth.uid()) and client_id = p_id) then
    raise exception 'No permitido';
  end if;
  if p_patch is null then p_patch := '{}'::jsonb; end if;
  if jsonb_typeof(p_patch) <> 'object' then raise exception 'Formato no válido'; end if;
  if p_qa is not null and jsonb_typeof(p_qa) <> 'object' then raise exception 'Formato no válido'; end if;

  select coalesce(data, '{}'::jsonb) into d from clients where id = p_id and rev = p_rev for update;
  if not found then return null; end if;

  for k, val in select * from jsonb_each(p_patch) loop
    if not (k = any(keys_ok)) then raise exception 'Campo no permitido: %', k; end if;
    if val is null or jsonb_typeof(val) = 'null' then
      d := d - k;
      continue;
    end if;
    if k = 'nut' and jsonb_typeof(val) <> 'array' then raise exception 'Formato no válido (nut)'; end if;
    if k <> 'nut' and jsonb_typeof(val) <> 'object' then raise exception 'Formato no válido (%)', k; end if;
    if k = 'nmac' then
      if coalesce((val->>'k')::numeric, 0) <= 0 then raise exception 'Faltan las calorías'; end if;
      select nombre into nm from nutricionistas where user_id = (select auth.uid());
      val := val || jsonb_build_object('by', 'nutri', 'nm', coalesce(nm, ''), 'at', now());
    end if;
    d := d || jsonb_build_object(k, val);
  end loop;

  if p_qa is not null then
    qa := coalesce(d #> '{q,a}', '{}'::jsonb);
    for k, val in select * from jsonb_each(p_qa) loop
      if not (k = any(qa_ok)) then raise exception 'Campo no permitido: %', k; end if;
      if val is null or jsonb_typeof(val) = 'null' then qa := qa - k; else qa := qa || jsonb_build_object(k, val); end if;
    end loop;
    d := jsonb_set(d, '{q}', coalesce(d->'q', '{}'::jsonb) || jsonb_build_object('a', qa), true);
  end if;

  update clients set data = d, rev = rev + 1, updated_at = now()
  where id = p_id and rev = p_rev
  returning rev into v;
  return v;
end
$function$;

revoke all on function public.nutri_client_patch(uuid, jsonb, integer, jsonb) from public, anon;
grant execute on function public.nutri_client_patch(uuid, jsonb, integer, jsonb) to authenticated;
