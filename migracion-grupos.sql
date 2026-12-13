-- Nexum · Grupos de atletas (quedadas + chat de grupo)
-- Pendiente de confirmar si está aplicada en Supabase (la primera ejecución quedó sin respuesta). Verificar antes de volver a lanzarla.

create table if not exists public.client_groups (
  id         uuid primary key default gen_random_uuid(),
  coach_id   uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name       text not null check (length(trim(name)) between 1 and 60),
  created_at timestamptz not null default now()
);
create index if not exists client_groups_coach on public.client_groups (coach_id);

create table if not exists public.client_group_members (
  group_id  uuid not null references public.client_groups(id) on delete cascade,
  client_id uuid not null references public.clients(id) on delete cascade,
  primary key (group_id, client_id)
);
create index if not exists cgm_client on public.client_group_members (client_id);

alter table public.client_groups enable row level security;
alter table public.client_group_members enable row level security;
revoke all on public.client_groups, public.client_group_members from anon;

create policy cg_all on public.client_groups for all to authenticated
  using (coach_id = (select auth.uid())) with check (coach_id = (select auth.uid()));

create policy cgm_all on public.client_group_members for all to authenticated
  using (exists (select 1 from public.client_groups g where g.id = group_id and g.coach_id = (select auth.uid())))
  with check (exists (select 1 from public.client_groups g where g.id = group_id and g.coach_id = (select auth.uid()))
          and exists (select 1 from public.clients c where c.id = client_id and c.coach_id = (select auth.uid())));

-- Eventos y chat pueden pertenecer a un grupo
alter table public.events add column if not exists group_id uuid references public.client_groups(id) on delete cascade;
alter table public.chat   add column if not exists group_id uuid references public.client_groups(id) on delete cascade;
create index if not exists events_group on public.events (group_id) where group_id is not null;
create index if not exists chat_group   on public.chat (group_id, id desc) where group_id is not null;

-- Un entrenador solo puede usar sus propios grupos (políticas restrictivas: se suman a las actuales)
create policy ev_group_own_ins on public.events as restrictive for insert to authenticated
  with check (group_id is null or exists (select 1 from public.client_groups g where g.id = group_id and g.coach_id = (select auth.uid())));
create policy ev_group_own_upd on public.events as restrictive for update to authenticated
  with check (group_id is null or exists (select 1 from public.client_groups g where g.id = group_id and g.coach_id = (select auth.uid())));
create policy chat_group_own_ins on public.chat as restrictive for insert to authenticated
  with check (group_id is null or exists (select 1 from public.client_groups g where g.id = group_id and g.coach_id = (select auth.uid())));
create policy chat_group_own_upd on public.chat as restrictive for update to authenticated
  with check (group_id is null or exists (select 1 from public.client_groups g where g.id = group_id and g.coach_id = (select auth.uid())));

-- Calendario del atleta: suma los eventos de sus grupos ('all' = para todos, sin grupo)
create or replace function public.client_events(p_u text, p_p text)
returns jsonb language sql stable security definer set search_path=public, extensions as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id',e.id,'title',e.title,'notes',e.notes,'day',e.day,'hora',e.hora,'by',e.owner_name,
      'all',e.client_id is null and e.group_id is null,'kind',e.kind,'link',e.link,
      'src',case when e.owner=c.coach_id then 'coach' else 'nutri' end
    ) order by e.day, e.hora),'[]'::jsonb)
  from clients c
  join events e on e.scope='client' and e.coach_id=c.coach_id
   and ( (e.client_id is null and e.group_id is null)
      or e.client_id=c.id
      or (e.group_id is not null and exists (select 1 from client_group_members m where m.group_id=e.group_id and m.client_id=c.id)) )
  where lower(c.usr)=lower(p_u) and c.pwd=crypt(p_p,c.pwd) and e.day>=current_date-90
$$;

-- Atleta: sus grupos
create or replace function public.client_groups_list(p_u text, p_p text)
returns table(id uuid, name text)
language sql stable security definer set search_path=public, extensions as $$
  select g.id, g.name from clients c
  join client_group_members m on m.client_id=c.id
  join client_groups g on g.id=m.group_id
  where lower(c.usr)=lower(p_u) and c.pwd=crypt(p_p,c.pwd)
  order by g.name
$$;

-- Atleta: leer y escribir en el chat de un grupo al que pertenece
create or replace function public.group_chat_list(p_u text, p_p text, p_group uuid)
returns table(id bigint, author text, is_coach boolean, body text, kind text, url text, created_at timestamptz)
language sql stable security definer set search_path=public, extensions as $$
  select m.id, m.author, m.is_coach, m.body, m.kind, m.url, m.created_at
  from chat m
  join clients c on lower(c.usr)=lower(p_u) and c.pwd=crypt(p_p,c.pwd)
  where m.ch='grp' and m.group_id=p_group
    and exists (select 1 from client_group_members x where x.group_id=p_group and x.client_id=c.id)
  order by m.id desc limit 100
$$;

create or replace function public.group_chat_send(p_u text, p_p text, p_group uuid, p_body text, p_kind text, p_url text)
returns void language plpgsql security definer set search_path=public, extensions as $$
declare c clients; g client_groups;
begin
  select * into c from clients where usr=lower(p_u) and pwd=crypt(p_p,pwd);
  if not found then raise exception 'No permitido'; end if;
  select gg.* into g from client_groups gg
    join client_group_members m on m.group_id=gg.id and m.client_id=c.id where gg.id=p_group;
  if not found then raise exception 'No permitido'; end if;
  if p_kind not in ('text','audio','video','image') then raise exception 'Datos no válidos'; end if;
  if length(trim(coalesce(p_body,'')))=0 and coalesce(p_url,'')='' then return; end if;
  insert into chat(coach, author, body, ch, client_id, kind, url, group_id)
  values (g.coach_id, c.name, left(trim(coalesce(p_body,'')),1000), 'grp', null, p_kind, coalesce(p_url,''), g.id);
end $$;

revoke all on function public.client_groups_list(text,text), public.group_chat_list(text,text,uuid), public.group_chat_send(text,text,uuid,text,text,text) from public;
grant execute on function public.client_groups_list(text,text), public.group_chat_list(text,text,uuid), public.group_chat_send(text,text,uuid,text,text,text) to anon, authenticated;

-- Aviso push de los mensajes de grupo (trigger aparte; el de siempre no se toca)
create or replace function public.push_chat_grp_trg() returns trigger
language plpgsql security definer set search_path=public, extensions as $$
declare it jsonb:='[]'; pv text; ttl text; gn text;
begin
  select name into gn from client_groups where id=NEW.group_id;
  pv:=push_prev(NEW.kind,NEW.body);
  ttl:='Grupo '||coalesce(gn,'')||' · '||coalesce(NEW.author,'');
  select coalesce(jsonb_agg(jsonb_build_object('owner',c.id,'kind','chat','title',ttl,'body',pv,'url','./#chat','tag','grp-'||NEW.group_id::text)),'[]') into it
    from client_group_members m join clients c on c.id=m.client_id
   where m.group_id=NEW.group_id and c.name is distinct from NEW.author and not coalesce(c.suspendido,false);
  if not coalesce(NEW.is_coach,false) then
    it:=it||jsonb_build_array(jsonb_build_object('owner',NEW.coach,'kind','chat','title',ttl,'body',pv,'url','./#chat','tag','grp-'||NEW.group_id::text));
  end if;
  perform push_post(it); return NEW;
exception when others then return NEW; end $$;
revoke all on function public.push_chat_grp_trg() from public, anon, authenticated;
drop trigger if exists push_chat_grp on public.chat;
create trigger push_chat_grp after insert on public.chat for each row when (NEW.ch='grp') execute function public.push_chat_grp_trg();
