-- Visadus · textos de avisos y correos (Nexum -> Visadus) y fin de las secuencias de "prueba de 7 días" del entrenador
-- Se pega UNA vez en el editor SQL de Supabase. Es seguro repetirlo: si algo no encaja, avisa y no cambia nada.
-- Reglas: el entrenador es gratis hasta 10 clientes (sin prueba). La prueba de 7 días queda solo para atletas sin entrenador.

do $mig$
declare d text; s1 int; s2 int; t1 int; t2 int; fn text;
 coach_loop text := $cl$
 for r in
  select co.id,co.nombre,co.email,co.ref_code,coalesce(co.avisos_mail,true) am,
   (co.created_at at time zone 'Europe/Madrid')::date ini,
   (coalesce(co.empresa_nombre,'')<>'' and coalesce(co.nif,'')<>'' and coalesce(co.iban_fin,'')<>'' and coalesce(co.precio,0)>0) rdy,
   (select count(*) from clients c where c.coach=co.id and not coalesce(c.suspendido,false)) ncl,
   (select count(*) from clients c where c.coach=co.id and not coalesce(c.suspendido,false) and jsonb_array_length(jarr(c.data->'sessions'))>0) nprog,
   (select count(*) from clients c where c.coach=co.id and cl_done(c.data)>0) ndone
  from coaches co
  where not coalesce(co.suspendido,false) and co.created_at>now()-interval '10 days'
   and not exists(select 1 from admins a where a.user_id=co.id)
 loop
  begin
   dsu:=v_dd-r.ini; nm:=coalesce(nullif(r.nombre,''),'entrenador');
   if dsu=1 then
    if not r.rdy then
     it:=it||nx_item(r.id,'staff','prueba','Termina de configurar tu cuenta','Añade los datos de tu empresa y tu precio: sin ellos no puedes dar de alta atletas. Son 3 minutos.','./#cob',1,null,'co-d1');
    elsif r.ncl=0 then
     it:=it||nx_item(r.id,'staff','prueba','Da de alta a tu primer atleta','En 1 minuto lo tienes dentro y puedes asignarle su primera sesión. Tu cuenta es gratis hasta 10 clientes.','./#cli',1,null,'co-d1');
    elsif r.nprog=0 then
     it:=it||nx_item(r.id,'staff','prueba','Programa su primera sesión','Tus atletas ya están dentro. Crea un entreno una sola vez y se repite cada semana sin que tengas que tocarlo.','./#cli',1,null,'co-d1');
    else
     it:=it||nx_item(r.id,'staff','prueba','Tus atletas ya tienen plan 💪','Entra y mira cómo van: verás sus entrenos, check-ins y quién necesita un empujón.','./#cli',1,null,'co-d1');
    end if;
   elsif dsu=2 then
    if r.ncl>0 and r.ndone=0 then
     it:=it||nx_item(r.id,'staff','prueba','Aún no han entrenado','Mándales un mensaje desde el chat: el primer entreno es el más difícil de arrancar.','./#chat',1,null,'co-d2');
    else
     it:=it||nx_item(r.id,'staff','prueba','Tu biblioteca de ejercicios','Tienes cientos de ejercicios con vídeo y puedes guardar los tuyos para reutilizarlos en cada plan.','./#lib',1,null,'co-d2');
    end if;
   elsif dsu=3 and coalesce(r.ref_code,'')<>'' then
    it:=it||nx_item(r.id,'staff','prueba','Invita a otro entrenador','Comparte tu código '||r.ref_code||': tu compañero paga un 5 % menos durante 3 meses y tú ganas un bono cada mes mientras siga activo.','./#acc',1,null,'co-d3');
   elsif dsu=4 then
    if r.ncl>0 then
     it:=it||nx_item(r.id,'staff','prueba','Tu equipo, de un vistazo','En tu panel ves quién entrena, quién falla y quién necesita atención. Así no se te escapa nadie.','./#cli',1,null,'co-d4');
    else
     it:=it||nx_item(r.id,'staff','prueba','Un atleta basta para verlo funcionar','Dalo de alta a un amigo o a ti mismo: en 2 minutos ves el seguimiento completo.','./#cli',1,null,'co-d4');
    end if;
   end if;
  exception when others then raise warning 'avisos_daily coach %: %',r.id,sqlerrm;
  end;
 end loop;
$cl$;
 lst_block text := $lb$
 select string_agg(c.name||' (atleta)',', ') into lst from clients c
  where not coalesce(c.suspendido,false) and c.coach is null and c.coach_id is null and c.prueba_hasta>now() and (c.prueba_hasta at time zone 'Europe/Madrid')::date-v_dd between 0 and 1
   and not (c.pago_estado='pagado' and c.pagado_hasta is not null and c.pagado_hasta>now());
$lb$;
begin
 -- 1) avisos diarios: el entrenador ya no tiene prueba (solo ayudas de los primeros 4 días) y se cambia Nexum por Visadus
 d := pg_get_functiondef('public.avisos_daily()'::regprocedure);
 s1 := position(E'\n for r in\n  select co.id,co.nombre' in d);
 s2 := position(E'\n for r in\n  select c.id,c.name,c.coach' in d);
 t1 := position(E'\n select string_agg(x.nm' in d);
 t2 := position(E'\n if lst is not null' in d);
 if s1=0 or s2<=s1 or t1<=s2 or t2<=t1 then raise exception 'avisos_daily no tiene la forma esperada; no se ha cambiado nada'; end if;
 d := substr(d,1,s1-1) || rtrim(coach_loop,E'\n') || E'\n' || substr(d,s2,t1-s2) || rtrim(lst_block,E'\n') || substr(d,t2);
 d := replace(d,'Nexum','Visadus');
 execute d;

 -- 2) correo de bienvenida del entrenador cuando guarda su correo después: misma plantilla bonita, sin "7 días de prueba"
 d := pg_get_functiondef('public.trg_av_co_upd()'::regprocedure);
 s1 := position('nx_mail(NEW.email,nm,''Bienvenido a Nexum'',' in d);
 s2 := position('''Configurar mi cuenta'')' in d);
 if s1=0 or s2<=s1 then raise exception 'trg_av_co_upd no tiene la forma esperada; no se ha cambiado nada'; end if;
 d := substr(d,1,s1-1) || 'nx_mail_t(''bienvenida_entrenador'',NEW.email,jsonb_build_object(''name'',nm))' || substr(d,s2+length('''Configurar mi cuenta'')'));
 d := replace(d,'Nexum','Visadus');
 execute d;

 -- 3) resto de textos de avisos y correos
 foreach fn in array array['trg_av_co_ins','trg_av_cl_ins','trg_av_inv_ins','trg_pm_after','admin_broadcast','nx_privacy_notify','nx_story_notify','push_test_raw'] loop
  for d in select pg_get_functiondef(p.oid) from pg_proc p where p.pronamespace='public'::regnamespace and p.proname=fn loop
   execute replace(d,'Nexum','Visadus');
  end loop;
 end loop;
 -- nx_mail (cambia el texto por defecto del botón)
 for d in select pg_get_functiondef(p.oid) from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='nx_mail' loop
  execute replace(d,'Abrir Nexum','Abrir Visadus');
 end loop;
end
$mig$;
