-- ============================================================================
-- Cuenta libre: los atletas de un entrenador que no cobra entran gratis
-- Proyecto Supabase: jkwhysytxypajunivqmc
--
-- NO está aplicada: se pega en el editor SQL de Supabase cuando Yeray lo apruebe.
-- Va junto con la publicación del index.html que permite a cualquier entrenador crear su cuenta sin cobros.
--
-- Qué hace
--   client_gate_raw(): si el entrenador NO cobra a sus atletas (sin los tres precios y sin Stripe ni cobro directo),
--   sus atletas entran sin pagar (ok = true). Hasta ahora necesitaban que el entrenador completara empresa, NIF,
--   IBAN y precios, y que el atleta pagara. Nada cambia para entrenadores que ya cobran.
--   Es la definición vigente en producción (27 dic 2026) con tres líneas añadidas (marcadas «NUEVO»/v_libre).
-- Idempotente.
-- ============================================================================

create or replace function public.client_gate_raw(p_u text, p_p text)
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
declare c record; k record; ready boolean; paid boolean; trial boolean; solo boolean; susp boolean; owner boolean; prem boolean; pp numeric;
        v_cobro boolean; v_lv text := public.nx_legal_version(); v_legal boolean; v_pre boolean; v_libre boolean;
begin
  select * into c from public.clients where lower(usr) = lower(p_u) and pwd = crypt(p_p, pwd) limit 1;
  if not found then return null; end if;
  solo := c.coach_id is null and c.coach is null;
  select * into k from public.coaches where id = c.coach_id;
  owner := k.id is not null and coalesce(k.cobra_directo,false);
  susp := coalesce(c.suspendido,false) or coalesce(k.suspendido,false);
  -- NUEVO: entrenador que no cobra a sus atletas (sin precios ni Stripe): sus atletas entran gratis
  v_libre := k.id is not null and not owner and not coalesce(k.stripe_charges_enabled,false)
             and coalesce(k.precio_3,0) = 0 and coalesce(k.precio_6,0) = 0 and coalesce(k.precio_9,0) = 0;
  ready := solo or v_libre or (k.id is not null and coalesce(k.empresa_nombre,'') <> '' and coalesce(k.nif,'') <> ''
           and coalesce(k.iban_fin,'') <> ''
           and coalesce(k.precio_3,0) > 0 and coalesce(k.precio_6,0) > 0 and coalesce(k.precio_9,0) > 0
           and (owner or coalesce(k.stripe_charges_enabled,false) or coalesce(k.prueba_hasta, now() + interval '1 day') > now()));
  select coalesce((value #>> '{}')::boolean, false) into v_cobro from app_config where key = 'cobro_premium';
  v_cobro := coalesce(v_cobro, false);
  paid  := c.pago_estado = 'pagado' and c.pagado_hasta is not null and c.pagado_hasta > now();
  trial := not paid and solo and (not v_cobro or (c.prueba_hasta is not null and c.prueba_hasta > now()));
  prem  := solo and coalesce(c.premium,false) and paid;
  select coalesce((value #>> '{}')::numeric, 9.95) into pp from app_config where key = 'premium_precio';
  select count(*) = 2 into v_legal from legal_acceptances where subject_kind = 'client' and subject_id = c.id and version = v_lv and doc in ('terminos','privacidad');
  v_pre := exists (select 1 from legal_acceptances where subject_kind = 'client' and subject_id = c.id and version = v_lv and doc = 'premium');
  return jsonb_build_object('ok', ready and (paid or trial or v_libre) and not susp, 'suspendido', susp,
    'coach_ready', ready, 'paid', paid,
    'prueba', trial, 'prueba_hasta', c.prueba_hasta, 'sin_coach', solo,
    'premium', prem, 'premium_precio', coalesce(pp, 9.95), 'quiere_entrenador', solo and coalesce(c.quiere_entrenador,false),
    'cobro_premium', v_cobro, 'lanzamiento', solo and not v_cobro and not paid,
    'legal_ok', v_legal, 'legal_version', v_lv, 'premium_ok', v_pre,
    'precio', coalesce(k.precio,0),
    'planes', jsonb_build_object('3', k.precio_3, '6', k.precio_6, '9', k.precio_9),
    'plan_meses', c.plan_meses,
    'coach', trim(coalesce(k.nombre,'') || ' ' || coalesce(k.apellidos,'')),
    'pay_url', k.pay_url, 'hasta', c.pagado_hasta,
    'stripe', owner or coalesce(k.stripe_charges_enabled,false),
    'suscrito', c.stripe_subscription_id is not null,
    'cuest', k.cuestionario,
    'coach_pres', case when k.presentacion is null then null else
       jsonb_build_object('video', k.presentacion->'video', 'bio', k.presentacion->'bio', 'redes', k.presentacion->'redes') end,
    'nutri', (select nz.nombre from nutri_clients nc join nutricionistas nz on nz.user_id = nc.nutri_id where nc.client_id = c.id limit 1));
end $function$;
