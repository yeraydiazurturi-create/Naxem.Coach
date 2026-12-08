-- Nexum · botón "Elegir hora" (enlace de reservas del entrenador)
-- NO aplicada. Aplicar solo con el visto bueno de Yeray.

alter table public.video_links add column if not exists booking_url text;
alter table public.video_links alter column url set default '';

-- El atleta (login propio, sin auth de Supabase) lee el enlace de reservas de SU entrenador.
create or replace function public.client_booking_link(p_u text, p_p text)
returns text
language sql
stable
security definer
set search_path to 'public', 'extensions'
as $$
  select vl.booking_url
  from clients c
  join video_links vl on vl.user_id = c.coach_id
  where lower(c.usr) = lower(p_u) and c.pwd = crypt(p_p, c.pwd)
    and coalesce(vl.booking_url, '') <> ''
  limit 1
$$;

revoke all on function public.client_booking_link(text, text) from public;
grant execute on function public.client_booking_link(text, text) to anon, authenticated;
