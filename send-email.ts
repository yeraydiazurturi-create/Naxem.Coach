import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.9.14";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const J = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info" } });
const esc = (v: unknown) => String(v ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\"/g, "&quot;");
const SITE = Deno.env.get("SITE_URL") || "https://getnaxem.netlify.app";

function shell(title: string, inner: string) {
  const G = "#1fa35a";
  return `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head><body style="margin:0;background:#f5eee4;font-family:Helvetica,Arial,sans-serif;color:#25161a"><table width="100%" cellpadding="0" cellspacing="0" bgcolor="#f5eee4" style="background:#f5eee4"><tr><td align="center" style="padding:24px 10px"><table width="600" cellpadding="0" cellspacing="0" bgcolor="#ffffff" style="max-width:600px;width:100%;background:#ffffff;border-radius:16px;overflow:hidden;border:1px solid rgba(80,50,40,.13)"><tr><td bgcolor="#0c0d12" style="background:#0c0d12;padding:12px 32px;font-size:12px;letter-spacing:2px;color:#f5eee4;text-transform:uppercase"><strong style="color:#ffffff">Visa<span style="color:${G}">dus</span></strong></td></tr><tr><td bgcolor="#f5ead9" style="padding:34px 32px 26px;background-color:#f5ead9;background-image:linear-gradient(160deg,#fbf4ea,#f0dfc4 70%)"><h1 style="margin:0;font-size:30px;line-height:1.15;color:#25161a">${esc(title)}</h1></td></tr><tr><td style="padding:26px 32px 30px;color:#25161a">${inner}</td></tr><tr><td bgcolor="#fbf8f2" style="background:#fbf8f2;border-top:1px solid rgba(80,50,40,.10);padding:20px 32px;font-size:12px;line-height:1.6;color:#76665e">Un abrazo,<br><strong style="color:#25161a">Yeray</strong> · Fundador de Visadus<br><br>Recibes este correo porque tienes una cuenta en Visadus. Puedes desactivar los avisos y los resúmenes por correo en Cuenta › Notificaciones.</td></tr></table></td></tr></table></body></html>`;
}
const btn = (href: string, t: string) => `<table cellpadding="0" cellspacing="0" style="margin:22px 0 0"><tr><td bgcolor="#1fa35a" style="background:#1fa35a;border-radius:12px"><a href="${esc(href)}" style="display:inline-block;color:#ffffff;font-weight:700;font-size:16px;text-decoration:none;padding:14px 30px">${esc(t)}</a></td></tr></table>`;
const p = (t: string) => `<p style="font-size:16px;line-height:1.6;margin:0 0 12px;color:#25161a">${t}</p>`;


// ---- Correos de bienvenida con el diseño nuevo (crema + verde Visadus) ----
const MAIL_IMG = Deno.env.get("MAIL_IMG") || "https://getnaxem.netlify.app/mail/img/";
const MAIL_APP = Deno.env.get("MAIL_APP") || "https://getnaxem.netlify.app";
const GR = "#1fa35a";
function welcomeHtml(c: { kicker: string; t1: string; t2: string; intro: string; blocks: [string, string, string][]; btn: string; note: string; close: string }) {
  const b = c.blocks.map((x, i) => `<tr><td style="padding:16px 24px 0"><table width="100%" cellpadding="0" cellspacing="0" bgcolor="#fbf4ea" style="background:#fbf4ea;border-radius:16px;border:1px solid rgba(80,50,40,.13)"><tr><td style="padding:24px 24px 0"><h2 style="margin:0 0 6px;font-size:22px;line-height:1.25;color:#25161a"><span style="display:inline-block;width:28px;height:28px;line-height:28px;text-align:center;border-radius:14px;background:${GR};color:#fff;font-size:14px;font-weight:700;margin-right:10px;vertical-align:middle">${i + 1}</span>${esc(x[0])}</h2><p style="margin:0;font-size:15px;line-height:1.55;color:#76665e">${esc(x[1])}</p></td></tr><tr><td align="center" style="padding:14px 0 0"><img src="${MAIL_IMG}${x[2]}" width="520" alt="" style="display:block;width:100%;max-width:520px;height:auto"></td></tr></table></td></tr>`).join("");
  return `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(c.t1)} ${esc(c.t2)}</title></head><body style="margin:0;background:#f5eee4;font-family:Helvetica,Arial,sans-serif;color:#25161a"><table width="100%" cellpadding="0" cellspacing="0" bgcolor="#f5eee4" style="background:#f5eee4"><tr><td align="center" style="padding:24px 10px"><table width="600" cellpadding="0" cellspacing="0" bgcolor="#ffffff" style="max-width:600px;width:100%;background:#ffffff;border-radius:16px;overflow:hidden;border:1px solid rgba(80,50,40,.13)">`
    + `<tr><td bgcolor="#0c0d12" style="background:#0c0d12;padding:12px 32px;font-size:12px;letter-spacing:2px;color:#f5eee4;text-transform:uppercase"><strong style="color:#ffffff">Visa<span style="color:${GR}">dus</span></strong> · ${esc(c.kicker)}</td></tr>`
    + `<tr><td bgcolor="#f5ead9" style="padding:40px 32px 30px;background-color:#f5ead9;background-image:linear-gradient(160deg,#fbf4ea,#f0dfc4 70%)"><h1 style="margin:0 0 14px;font-size:36px;line-height:1.1;color:#25161a">${esc(c.t1)}<br><span style="color:${GR}">${esc(c.t2)}</span></h1><p style="margin:0;font-size:17px;line-height:1.5;color:#76665e">${esc(c.intro)}</p></td></tr>`
    + `<tr><td align="center" style="padding:28px 32px 8px"><table cellpadding="0" cellspacing="0"><tr><td bgcolor="${GR}" style="background:${GR};border-radius:12px"><a href="${MAIL_APP}" style="display:inline-block;color:#ffffff;font-weight:700;font-size:17px;text-decoration:none;padding:16px 36px">${esc(c.btn)}</a></td></tr></table><div style="margin-top:10px;font-size:13px;color:#76665e">${esc(c.note)}</div></td></tr><tr><td style="padding:12px 0 0;font-size:0;line-height:0">&nbsp;</td></tr>`
    + b
    + `<tr><td style="padding:32px 32px 8px"><div style="font-size:12px;letter-spacing:2px;text-transform:uppercase;font-weight:700;color:#9a7a3d;margin-bottom:8px">De Yeray</div><p style="margin:0;font-size:16px;line-height:1.6;color:#25161a">${esc(c.close)}</p></td></tr>`
    + `<tr><td align="center" style="padding:20px 32px 34px"><table cellpadding="0" cellspacing="0"><tr><td style="border:2px solid ${GR};border-radius:12px"><a href="${MAIL_APP}" style="display:inline-block;color:${GR};font-weight:700;font-size:16px;text-decoration:none;padding:13px 32px">${esc(c.btn)}</a></td></tr></table></td></tr>`
    + `<tr><td bgcolor="#fbf8f2" style="background:#fbf8f2;border-top:1px solid rgba(80,50,40,.10);padding:22px 32px;font-size:14px;line-height:1.6;color:#76665e">Un abrazo,<br><strong style="color:#25161a">Yeray</strong> · Fundador de Visadus<br><br><span style="font-size:12px">Si prefieres no recibir más correos de este tipo, respóndeme y lo quito.</span></td></tr></table></td></tr></table></body></html>`;
}
function renderWelcome(t: string, d: any) {
  const n = String(d.name || "").trim().split(/\s+/)[0].slice(0, 40) || "ahí";
  if (t === "bienvenida_entrenador") {
    return { subject: `${n}, ya estás dentro de Visadus`, text: `Hola ${n}, ya estás dentro. Visadus te ayuda a controlar el descanso, la alimentación y el estado diario de tus atletas. Empieza: da de alta a tu primer atleta, pon tu enlace de reservas y mira su primer check-in. ${MAIL_APP}`,
      html: welcomeHtml({ kicker: "Para entrenadores", t1: `Hola ${n},`, t2: "ya estás dentro", intro: "Soy Yeray, el fundador. Visadus te ayuda a controlar el descanso, la alimentación y el estado diario de tus atletas. Empieza en 10 minutos:", blocks: [["Da de alta a tu primer atleta", "Crea su ficha y deja que complete el cuestionario inicial.", "fade-hoy.jpg"], ["Pon tu enlace de reservas", "Tus atletas elegirán hora de videollamada directamente en tu agenda.", "fade-pedir-videollamada.jpg"], ["Mira su primer check-in", "En un minuto al día sabrás cómo llega a cada sesión.", "fade-checkin.jpg"]], btn: "Abrir Visadus", note: "Tu cuenta es gratis hasta 10 clientes. Tres pasos y tu primer atleta ya está dentro.", close: "Si algo no te cuadra, respóndeme a este correo. Lo leo yo." }) };
  }
  if (t === "bienvenida_atleta") {
    const co = String(d.coach || "").trim().slice(0, 60);
    if (co) return { subject: `${n}, ya estás dentro de Visadus`, text: `Hola ${n}, ${co} ya te tiene en su panel. Haz tu primer check-in: ${MAIL_APP}`,
      html: welcomeHtml({ kicker: "Bienvenida", t1: `Hola ${n},`, t2: "ya estás dentro", intro: `${co} ya te tiene en su panel. Así vais a trabajar juntos:`, blocks: [["Check-in diario, 1 minuto", "Cuéntale cómo has dormido y cómo te sientes: él ajusta tu plan.", "fade-checkin.jpg"], ["Mira tu evolución", "Tu progreso, siempre a mano.", "fade-evolucion.jpg"], ["Habla con él cuando quieras", "Pide una videollamada desde la app y elige hora en su agenda.", "fade-pedir-videollamada.jpg"]], btn: "Hacer mi primer check-in", note: "Un minuto y tu entrenador ya tiene tu día.", close: "Cualquier duda, respóndeme a este correo." }) };
    return { subject: `${n}, te estamos buscando entrenador`, text: `Hola ${n}, quiero que tengas entrenador cuanto antes. Mientras tanto, completa tu cuestionario: ${MAIL_APP}`,
      html: welcomeHtml({ kicker: "Bienvenida", t1: `Hola ${n},`, t2: "te estamos buscando entrenador", intro: "Quiero que tengas entrenador cuanto antes. Estoy buscando el mejor encaje para ti y te escribo en cuanto esté listo. Mientras tanto:", blocks: [["Completa tu cuestionario", "Así tu entrenador empezará con ventaja desde el primer día.", "fade-hoy.jpg"], ["Conoce la app", "Check-in diario, evolución y chat con tu entrenador, todo en un sitio.", "fade-chat.jpg"]], btn: "Completar mi cuestionario", note: "Así tu entrenador empezará con ventaja desde el primer día.", close: "Cualquier duda, respóndeme a este correo." }) };
  }
  return null;
}

function render(t: string, d: any): { subject: string; html: string; text: string } | null {
  if (t === "aviso") {
    const title = String(d.title || "Visadus").slice(0, 150);
    const paras = String(d.body || "").split(/\n+/).map((x) => x.trim()).filter(Boolean);
    const hi = d.name ? `Hola ${esc(d.name)},` : "Hola,";
    return { subject: title, text: `Hola${d.name ? " " + d.name : ""}: ${paras.join(" ")} ${SITE}`,
      html: shell(title, p(hi) + paras.map((x) => p(esc(x))).join("") + btn(SITE, String(d.cta || "Abrir Visadus").slice(0, 60))) };
  }
  if (t === "weekly") {
    const s = +d.sessions || 0, c = +d.checkins || 0;
    const msg = s >= 3 ? "Semana sólida. Mantén el ritmo." : s > 0 ? "Buen comienzo. Intenta sumar una sesión más esta semana." : "Esta semana no hay entrenos registrados. Empieza con una sesión corta hoy.";
    return { subject: "Tu resumen semanal en Visadus", text: `Hola ${d.name}: esta semana ${s} entrenos y ${c} check-ins. ${msg} ${SITE}`,
      html: shell("Tu semana", p(`Hola ${esc(d.name)},`) + `<table style="width:100%;border-collapse:collapse;margin:8px 0 14px"><tr><td style="padding:12px;background:#fbf4ea;border:1px solid rgba(80,50,40,.13);border-radius:14px;text-align:center"><b style="font-size:28px;color:#1fa35a">${s}</b><br><span style="font-size:12px;color:#6f685e">entrenos hechos</span></td><td style="width:10px"></td><td style="padding:12px;background:#fbf4ea;border:1px solid rgba(80,50,40,.13);border-radius:14px;text-align:center"><b style="font-size:28px;color:#1fa35a">${c}</b><br><span style="font-size:12px;color:#6f685e">check-ins</span></td></tr></table>` + p(esc(msg)) + btn(SITE, "Abrir Visadus")) };
  }
  if (t === "coach") {
    const names: string[] = Array.isArray(d.names) ? d.names : [];
    const risk = +d.risk || 0;
    return { subject: risk ? `${risk} atleta${risk > 1 ? "s" : ""} necesita${risk > 1 ? "n" : ""} atención` : "Tu resumen semanal de atletas", text: `Hola ${d.name}: ${d.total} atletas, ${risk} sin actividad en 3 días o más. ${names.join(", ")} ${SITE}`,
      html: shell("Tu equipo esta semana", p(`Hola ${esc(d.name)}, tienes <b>${+d.total || 0}</b> atletas activos.`) + (risk ? p(`<b>${risk}</b> llevan 3 días o más sin actividad:`) + `<ul style="margin:0 0 10px;padding-left:20px;font-size:15px;line-height:1.6">${names.slice(0, 15).map((n) => `<li>${esc(n)}</li>`).join("")}</ul>` + p("Un mensaje a tiempo es lo que más ayuda a que no abandonen.") : p("Todos están al día. Buen trabajo.")) + btn(SITE, "Abrir Visadus")) };
  }
  if (t === "acceso") {
    return { subject: "Tu acceso a Visadus", text: `Hola ${d.name}: entra en ${SITE} con usuario ${d.usr} y contraseña ${d.pwd}.`,
      html: shell("Tu acceso a Visadus", p(`Hola ${esc(d.name)}, tu entrenador te ha dado de alta.`) + `<div style="background:#fbf4ea;border:1px solid rgba(80,50,40,.13);border-radius:14px;padding:16px;font-size:15px;line-height:1.7">Usuario: <b>${esc(d.usr)}</b><br>Contraseña: <b>${esc(d.pwd)}</b></div>` + p("<br>Entra desde el móvil y elige «Añadir a pantalla de inicio» para usarla como una app y recibir avisos.") + btn(SITE, "Entrar en Visadus")) };
  }
  const w = renderWelcome(t, d); if (w) return w;
  if (t === "test") return { subject: "Prueba de correo de Visadus", text: "Los correos funcionan.", html: shell("Los correos funcionan", p("Este es un mensaje de prueba de Visadus.")) };
  return null;
}

async function deliver(to: string, subject: string, html: string, text: string) {
  const gu = Deno.env.get("GMAIL_USER"), gp = Deno.env.get("GMAIL_APP_PASSWORD"), rk = Deno.env.get("RESEND_API_KEY");
  if (gu && gp) {
    const tr = nodemailer.createTransport({ host: "smtp.gmail.com", port: 465, secure: true, auth: { user: gu, pass: gp.replace(/\s+/g, "") } });
    await tr.sendMail({ from: `Visadus <${gu}>`, to, subject, html, text });
    return;
  }
  if (rk) {
    const r = await fetch("https://api.resend.com/emails", { method: "POST", headers: { Authorization: `Bearer ${rk}`, "Content-Type": "application/json" }, body: JSON.stringify({ from: Deno.env.get("RESEND_FROM") || "Visadus <onboarding@resend.dev>", to: [to], subject, html, text }) });
    if (!r.ok) throw new Error("Resend " + r.status + " " + (await r.text()).slice(0, 200));
    return;
  }
  throw new Error("EMAIL_NO_CONFIGURADO");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return J({});
  if (req.method !== "POST") return J({ error: "POST" }, 405);
  let body: any;
  try { body = await req.json(); } catch { return J({ error: "JSON no válido" }, 400); }
  const { data: cfg } = await db.from("push_cfg").select("v").eq("k", "secret").maybeSingle();
  const internal = !!cfg && req.headers.get("x-push-secret") === cfg.v;
  let uid: string | null = null;
  if (!internal) {
    const tk = (req.headers.get("authorization") || "").replace(/^Bearer\s+/i, "");
    const { data: u } = await db.auth.getUser(tk);
    uid = u?.user?.id || null;
    if (!uid) return J({ error: "No autorizado" }, 401);
  }
  // Un entrenador (no la base de datos) manda como mucho 10 correos por llamada y 40 al día
  const items: any[] = (Array.isArray(body.items) ? body.items : [body]).slice(0, internal ? 200 : 10);
  if (!internal && items.length) {
    const { data: okq } = await db.rpc("nx_mail_take", { p_owner: uid, p_n: items.length, p_max: 40 });
    if (!okq) return J({ error: "Has llegado al límite diario de correos. Inténtalo mañana." }, 429);
  }
  const out: any[] = [];
  for (const it of items) {
    try {
      let to = String(it.to || "").trim(), data = it.data || {}, tpl = it.template;
      if (!internal) {
        if (tpl === "test") { const { data: u } = await db.auth.admin.getUserById(uid!); to = u?.user?.email || ""; }
        else if (tpl === "acceso" && it.client_id) {
          const { data: c } = await db.from("clients").select("name,usr,pwd_plain,coach,data").eq("id", it.client_id).maybeSingle();
          if (!c || c.coach !== uid) throw new Error("No permitido");
          to = String(it.to || c.data?.prof?.email || "").trim();
          data = { name: c.name, usr: c.usr, pwd: c.pwd_plain || "(la que te dio tu entrenador)" };
        } else throw new Error("No permitido");
      }
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(to)) throw new Error("Email no válido");
      const m = render(tpl, data);
      if (!m) throw new Error("Plantilla desconocida");
      await deliver(to, m.subject, m.html, m.text);
      out.push({ to, ok: true });
    } catch (e: any) { out.push({ ok: false, error: String(e?.message || e) }); }
  }
  const bad = out.find((o) => !o.ok);
  return J({ results: out, ok: !bad, error: bad?.error }, bad ? (bad.error === "EMAIL_NO_CONFIGURADO" ? 503 : 400) : 200);
});
