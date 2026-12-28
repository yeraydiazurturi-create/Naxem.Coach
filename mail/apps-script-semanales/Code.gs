// Visadus - correos semanales a atletas (lunes a viernes) - DISEÑO NUEVO (claro, granate y crema)
// Las imágenes fade-*.jpg nuevas (carpeta img/ de correos-redisenados/semanales) deben subirse a /mail/img/ de la web antes de activar.
// MODO_PRUEBA = true: solo envia a TU_EMAIL_PRUEBA.
var MODO_PRUEBA = true;
var TU_EMAIL_PRUEBA = 'PEGA_AQUI_TU_CORREO';
var SUPABASE_URL = 'https://jkwhysytxypajunivqmc.supabase.co';
var IMG = 'https://getnaxem.netlify.app/mail/img/';
var APP = 'https://getnaxem.netlify.app';

// Cada correo: asunto, titulo, intro, bloques [titulo, texto, imagen], boton, cierre
var CORREOS = {
  1: { kicker: 'Lunes · Arranque', asunto: '{n}, empieza la semana con buen pie', titulo: 'Nueva semana,|{n}',
    intro: 'Soy Yeray. No necesitas una semana perfecta, solo una semana constante. Hoy basta con una cosa:',
    bloques: [['Mira lo que tienes por delante', 'Tus próximos eventos y tu plan de la semana, en un vistazo.', 'fade-proximos-eventos.jpg'],
              ['Empieza por lo fácil', 'Un check-in de 1 minuto y ya has ganado el lunes.', 'fade-hoy.jpg']],
    boton: 'Ver mi semana', cierre: 'Que tengas una gran semana.' },
  2: { kicker: 'Martes · Check-in', asunto: '{n}, ¿cómo llegas hoy?', titulo: '¿Cómo llegas|hoy, {n}?',
    intro: 'Soy Yeray. Tu entrenador ajusta tu plan con lo que le cuentas, y un día sin datos es un día a ciegas. Son 60 segundos:',
    bloques: [['Sueño, ánimo y energía', 'Tres respuestas rápidas. Sin pensarlo mucho.', 'fade-checkin.jpg']],
    boton: 'Hacer mi check-in', cierre: 'Gracias por contarlo, de verdad ayuda.' },
  3: { kicker: 'Miércoles · Progreso', asunto: '{n}, mira lo que ya has conseguido', titulo: 'Mitad de semana,|{n}',
    intro: 'Soy Yeray. A mitad de semana es fácil ver lo que falta. Hoy mira lo que ya llevas:',
    bloques: [['Tu evolución, a mano', 'Cada check-in suma. Mira cómo ha ido cambiando tu semana.', 'fade-evolucion.jpg']],
    boton: 'Ver mi evolución', cierre: 'Lo estás haciendo mejor de lo que crees.' },
  4: { kicker: 'Jueves · Recuperación', asunto: '{n}, hoy toca cuidarte', titulo: 'Hoy toca|recuperar, {n}',
    intro: 'Soy Yeray. Los resultados no se hacen solo entrenando: se hacen descansando bien. Esta noche, tres cosas sencillas:',
    bloques: [['Duerme a tu hora', 'Pantallas fuera un rato antes y la cena ligera.', 'fade-hoy.jpg'],
              ['Cuéntale cómo has dormido', 'Mañana lo verás reflejado en tu check-in.', 'fade-checkin.jpg']],
    boton: 'Registrar mi descanso', cierre: 'Descansa, que mañana se nota.' },
  5: { kicker: 'Viernes · Revisión semanal', asunto: '{n}, toca tu revisión semanal', titulo: 'Cerramos|la semana, {n}',
    intro: 'Soy Yeray. Es viernes y toca el momento más útil de la semana para tu entrenador: tu revisión semanal. Te lleva unos 3 minutos:',
    bloques: [['Cuéntale cómo ha ido', 'Qué te ha costado, qué te ha gustado y cómo te has sentido. Con eso ajusta tu plan de la semana que viene.', 'fade-evolucion.jpg'],
              ['¿Algo que no puedas resolver por chat?', 'Pide una videollamada y elige hora en su agenda.', 'fade-pedir-videollamada.jpg']],
    boton: 'Rellenar mi revisión semanal', cierre: 'Gracias por tomártelo en serio, se nota en tus resultados.' }
};

function html_(c, n) {
  var t = function (s) { return s.split('{n}').join(n); };
  var h = t(c.titulo).split('|');
  var o = '<body style="margin:0;background:#f5eee4;font-family:Helvetica,Arial,sans-serif;color:#25161a">'
    + '<table width="100%" cellpadding="0" cellspacing="0" bgcolor="#f5eee4" style="background:#f5eee4"><tr><td align="center" style="padding:24px 10px">'
    + '<table width="600" cellpadding="0" cellspacing="0" bgcolor="#ffffff" style="max-width:600px;width:100%;background:#ffffff;border-radius:16px;overflow:hidden;border:1px solid rgba(80,50,40,.13)">'
    + '<tr><td bgcolor="#0c0d12" style="background:#0c0d12;padding:12px 32px;font-size:12px;letter-spacing:2px;color:#f5eee4;text-transform:uppercase"><strong style="color:#ffffff">Visa<span style="color:#1fa35a">dus</span></strong> · ' + c.kicker + '</td></tr>'
    + '<tr><td bgcolor="#f5ead9" style="padding:40px 32px 30px;background-color:#f5ead9;background-image:linear-gradient(160deg,#fbf4ea,#f0dfc4 70%)"><h1 style="margin:0 0 14px;font-size:36px;line-height:1.1;color:#25161a">' + h[0] + '<br><span style="color:#1fa35a">' + h[1] + '</span></h1>'
    + '<p style="margin:0;font-size:17px;line-height:1.5;color:#76665e">' + c.intro + '</p></td></tr>'
    + '<tr><td align="center" style="padding:28px 32px 8px"><table cellpadding="0" cellspacing="0"><tr><td bgcolor="#1fa35a" style="background:#1fa35a;border-radius:12px"><a href="' + APP + '" style="display:inline-block;color:#ffffff;font-weight:700;font-size:17px;text-decoration:none;padding:16px 36px">' + c.boton + '</a></td></tr></table></td></tr>'
    + '<tr><td style="padding:12px 0 0;font-size:0;line-height:0">&nbsp;</td></tr>';
  c.bloques.forEach(function (b) {
    o += '<tr><td style="padding:16px 24px 0"><table width="100%" cellpadding="0" cellspacing="0" bgcolor="#fbf4ea" style="background:#fbf4ea;border-radius:16px;border:1px solid rgba(80,50,40,.13)">'
      + '<tr><td style="padding:24px 24px 0"><h2 style="margin:0 0 6px;font-size:22px;line-height:1.25;color:#25161a">' + b[0] + '</h2>'
      + '<p style="margin:0;font-size:15px;line-height:1.55;color:#76665e">' + b[1] + '</p></td></tr>'
      + '<tr><td align="center" style="padding:14px 0 0"><img src="' + IMG + b[2] + '" width="520" alt="" style="display:block;width:100%;max-width:520px;height:auto"></td></tr></table></td></tr>';
  });
  o += '<tr><td style="padding:32px 32px 8px"><div style="font-size:12px;letter-spacing:2px;text-transform:uppercase;font-weight:700;color:#9a7a3d;margin-bottom:8px">De Yeray</div>'
    + '<p style="margin:0;font-size:16px;line-height:1.6;color:#25161a">' + c.cierre + ' Si algo no te cuadra, respóndeme a este correo.</p></td></tr>'
    + '<tr><td align="center" style="padding:20px 32px 34px"><table cellpadding="0" cellspacing="0"><tr><td style="border:2px solid #1fa35a;border-radius:12px"><a href="' + APP + '" style="display:inline-block;color:#1fa35a;font-weight:700;font-size:16px;text-decoration:none;padding:13px 32px">' + c.boton + '</a></td></tr></table></td></tr>'
    + '<tr><td bgcolor="#fbf8f2" style="background:#fbf8f2;border-top:1px solid rgba(80,50,40,.10);padding:22px 32px;font-size:14px;line-height:1.6;color:#76665e">Un abrazo,<br><strong style="color:#25161a">Yeray</strong> · Fundador de Visadus<br><br><span style="font-size:12px">Si prefieres no recibir más correos de este tipo, respóndeme y lo quito.</span></td></tr>'
    + '</table></td></tr></table></body>';
  return o;
}

function atletas_() {
  var p = PropertiesService.getScriptProperties();
  var key = p.getProperty('SUPABASE_ANON');
  var r = UrlFetchApp.fetch(SUPABASE_URL + '/rest/v1/rpc/weekly_atletas', {
    method: 'post', contentType: 'application/json',
    headers: { apikey: key, Authorization: 'Bearer ' + key },
    payload: JSON.stringify({ p_token: p.getProperty('WEEKLY_TOKEN') }),
    muteHttpExceptions: true
  });
  if (r.getResponseCode() !== 200) { throw new Error('Supabase ' + r.getResponseCode() + ': ' + r.getContentText()); }
  return JSON.parse(r.getContentText());
}

function enviarDia_(dia) {
  var c = CORREOS[dia];
  var lista = MODO_PRUEBA ? [{ nombre: 'Prueba', email: TU_EMAIL_PRUEBA }] : atletas_();
  lista.forEach(function (a) {
    if (!a.email || a.email.indexOf('@') < 0) { return; }
    GmailApp.sendEmail(a.email, c.asunto.split('{n}').join(a.nombre), 'Abre este correo en un cliente con HTML.',
      { htmlBody: html_(c, a.nombre), name: 'Yeray - Visadus' });
  });
}

function enviarLunes() { enviarDia_(1); }
function enviarMartes() { enviarDia_(2); }
function enviarMiercoles() { enviarDia_(3); }
function enviarJueves() { enviarDia_(4); }
function enviarViernes() { enviarDia_(5); }

// Ejecutar UNA vez cuando quieras activar los envios.
function crearDisparadores() {
  borrarDisparadores();
  var S = ScriptApp.WeekDay;
  var plan = [['enviarLunes', S.MONDAY, 8], ['enviarMartes', S.TUESDAY, 9], ['enviarMiercoles', S.WEDNESDAY, 13],
              ['enviarJueves', S.THURSDAY, 18], ['enviarViernes', S.FRIDAY, 7]];
  plan.forEach(function (x) {
    ScriptApp.newTrigger(x[0]).timeBased().onWeekDay(x[1]).atHour(x[2]).nearMinute(0).create();
  });
}

function borrarDisparadores() {
  ScriptApp.getProjectTriggers().forEach(function (t) { ScriptApp.deleteTrigger(t); });
}
