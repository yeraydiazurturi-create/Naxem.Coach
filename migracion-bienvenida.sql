-- Correos de bienvenida con el diseño nuevo (29 dic 2026, versión 2: sin prueba de 7 días para entrenadores)
-- Ejecutar UNA vez en el editor SQL de Supabase. Es idempotente. No cambia nada más.
-- Qué hace:
--  1) Entrenador nuevo: correo de bienvenida con plantilla bonita, al instante de crear su cuenta.
--  2) Atleta que se registra SOLO: correo de bienvenida bonito al instante de guardar su correo
--     (al registrarse solo tiene usuario, sin correo; el correo se pide justo después).
--     Los atletas dados de alta por un entrenador no reciben bienvenida (ya reciben el correo de acceso).
--  3) Duplicados: marca 'welcome-mail' de «una sola vez por persona» (ya existía).
-- Requiere desplegar antes send-email con las plantillas bienvenida_entrenador y bienvenida_atleta.

alter table public.clients add column if not exists alta_solo boolean not null default false;

create or replace function public.trg_cl_alta_solo() returns trigger language plpgsql as $$
begin
 if NEW.coach is null and NEW.coach_id is null then NEW.alta_solo:=true; end if;
 return NEW;
end $$;
drop trigger if exists cl_alta_solo on public.clients;
create trigger cl_alta_solo before insert on public.clients for each row execute function public.trg_cl_alta_solo();

create or replace function public.nx_mail_t(p_tpl text,p_to text,p_data jsonb) returns jsonb language sql immutable as
$$ select case when coalesce(p_to,'')~'^[^@\s]+@[^@\s]+\.[^@\s]+$' then jsonb_build_object('template',p_tpl,'to',p_to,'data',p_data) end $$;

create or replace function public.trg_av_co_ins() returns trigger language plpgsql security definer set search_path=public,extensions as $$
declare it jsonb:='[]'; a record; nm text:=coalesce(nullif(NEW.nombre,''),'entrenador'); lbl text:=trim(coalesce(NEW.nombre,'')||' '||coalesce(NEW.apellidos,''));
begin
 it:=it||nx_item(NEW.id,'staff','prueba','Bienvenido a Nexum 🚀','Tu cuenta es gratis hasta 10 clientes. Configura tu cuenta y da de alta a tu primer atleta.','./#cob',1,null,'welcome',null,false);
 if coalesce(NEW.avisos_mail,true) and coalesce(NEW.email,'')<>'' then
  it:=it||nx_item(NEW.id,'staff','prueba','','','./',1,null,'welcome-mail',
   nx_mail_t('bienvenida_entrenador',NEW.email,jsonb_build_object('name',nm)),false,false);
 end if;
 for a in select a2.user_id,coalesce(a2.nombre,'') nom,(select u.email from auth.users u where u.id=a2.user_id) em from admins a2 loop
  it:=it||nx_item(a.user_id,'staff','admin','🚀 Nuevo entrenador en Nexum',lbl||case when coalesce(NEW.localidad,'')<>'' then ' · '||NEW.localidad else '' end||case when coalesce(NEW.email,'')<>'' then ' · '||NEW.email else '' end,'./#adm',2,null,'adm-newco-'||NEW.id,
    nx_mail(a.em,coalesce(nullif(a.nom,''),'Yeray'),'Nuevo entrenador en Nexum',lbl||' se ha registrado como entrenador (gratis hasta 10 clientes).'||case when coalesce(NEW.email,'')<>'' then E'\nCorreo: '||NEW.email else '' end,'Abrir el panel'));
 end loop;
 perform notify(it);
 return NEW;
exception when others then return NEW; end $$;

create or replace function public.trg_av_cl_upd() returns trigger language plpgsql security definer set search_path=public,extensions as $$
declare it jsonb:='[]'; n0 int; n1 int; v_id text; v_nm text; a record; nm text:=coalesce(nullif(NEW.name,''),'Un atleta'); ttl text; bdy text; em text; solo boolean;
begin
 if OLD.data is not distinct from NEW.data and OLD.pago_estado is not distinct from NEW.pago_estado then return NEW; end if;
 solo:=NEW.coach is null and NEW.coach_id is null;
 n0:=cl_done(OLD.data); n1:=cl_done(NEW.data);
 if n1>n0 then
  select s->>'id',coalesce(nullif(s->>'name',''),'su entreno') into v_id,v_nm from jsonb_array_elements(jarr(NEW.data->'sessions')) s
   where s->>'done'='true' and not exists(select 1 from jsonb_array_elements(jarr(OLD.data->'sessions')) o where o->>'id'=s->>'id' and o->>'done'='true')
   order by s->>'date' desc nulls last limit 1;
  if NEW.coach is not null then
   it:=it||nx_item(NEW.coach,'staff','actividad','💪 '||nm||' ha entrenado','«'||coalesce(v_nm,'su entreno')||'» completado.','./#cli',1,null,'done-'||NEW.id||'-'||coalesce(v_id,n1::text));
  end if;
  if n1 in (1,3,5,10,25,50,100,200) then
   select t,b into ttl,bdy from (values
     (1,'🔥 ¡Primer entreno completado!','Así se empieza. Tu constancia arranca hoy.'),
     (3,'⚡ 3 entrenos completados','Ya estás cogiendo ritmo. ¡Sigue así!'),
     (5,'💪 5 entrenos completados','Esto ya es un hábito en construcción.'),
     (10,'🏆 10 entrenos completados','Doble dígito. Tu yo de hace un mes estaría orgulloso.'),
     (25,'🏅 25 entrenos completados','Un cuarto de centenar. La constancia gana.'),
     (50,'🥇 50 entrenos completados','Medio centenar. Eres de los que no fallan.'),
     (100,'👑 100 entrenos completados','Cien sesiones. Esto ya es otro nivel.'),
     (200,'🚀 200 entrenos completados','Doscientas. Leyenda.')) v(n,t,b) where v.n=n1;
   it:=it||nx_item(NEW.id,'client','logro',ttl,bdy,'./#pro',1,null,'logro-'||n1);
  end if;
 end if;
 if coalesce(NEW.data->>'pu','')<>coalesce(OLD.data->>'pu','') and NEW.coach is not null then
  it:=it||nx_item(NEW.id,'client','plan','🗓️ Tu entrenador ha actualizado tu plan','Hay cambios en tus entrenos. Échales un vistazo.','./#ent',1,'plan');
 end if;
 if NEW.pago_estado='pagado' and OLD.pago_estado is distinct from 'pagado' then
  it:=it||nx_item(NEW.id,'client','pago','Pago recibido ✅','Ya tienes acceso completo a tu plan. ¡A por ello!','./',1,'paid');
  if NEW.coach is not null then
   it:=it||nx_item(NEW.coach,'staff','pago','💶 '||nm||' ha pagado','Su plan está activo y ya puede entrenar.','./#cli',2,'paid-'||NEW.id);
  end if;
  for a in select user_id from admins loop
   it:=it||nx_item(a.user_id,'staff','admin','💶 Atleta de pago: '||nm,'Ha activado su plan.','./#adm',1,'adm-paid-'||NEW.id);
  end loop;
 end if;
 em:=NEW.data->'prof'->>'email';
 if NEW.alta_solo and coalesce(OLD.data->'prof'->>'email','')='' and coalesce(em,'')<>'' and (NEW.data->'prof'->>'maila') is distinct from 'false' then
  it:=it||nx_item(NEW.id,'client','prueba','','',  './',1,null,'welcome-mail',
    nx_mail_t('bienvenida_atleta',em,jsonb_build_object('name',nm,'coach',(select nullif(trim(coalesce(c2.nombre,'')||' '||coalesce(c2.apellidos,'')),'') from coaches c2 where c2.id=NEW.coach))),false,false);
 end if;
 perform notify(it);
 return NEW;
exception when others then return NEW; end $$;
