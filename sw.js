/* Nexum · service worker (notificaciones push + modo sin conexión) */
const VER = "nx-2026-12-22-5";
const CORE = ["./", "index.html", "manifest.webmanifest", "manifest-entrenadores.webmanifest", "manifest-atletas.webmanifest", "apple-touch-icon.png", "icon-192.png", "icon-512.png"];

self.addEventListener("install", e => {
  e.waitUntil(
    caches.open(VER)
      .then(c => Promise.all(CORE.map(u => c.add(new Request(u, { cache: "reload" })).catch(() => {}))))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", e => {
  e.waitUntil(
    caches.keys()
      .then(ks => Promise.all(ks.filter(k => k.startsWith("nx-") && k !== VER).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", e => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  // Página: primero red (para tener siempre la última versión), si no hay conexión, la copia guardada.
  if (req.mode === "navigate") {
    e.respondWith(
      fetch(req)
        .then(r => { if (r.ok) { const c = r.clone(); caches.open(VER).then(x => x.put(/^\/(entrenadores|atletas)\/?$/.test(url.pathname) ? url.pathname.replace(/\/$/, "") : "index.html", c)); } return r; })
        .catch(() => (/^\/(entrenadores|atletas)\/?$/.test(url.pathname) ? caches.match(url.pathname.replace(/\/$/, "")) : Promise.resolve()).then(r => r || caches.match("index.html")).then(r => r || caches.match("./")))
    );
    return;
  }

  // Archivos propios (iconos, manifiesto), fuentes de Google y librería de Supabase: caché y actualización en segundo plano.
  const cacheable =
    (url.origin === self.location.origin && !url.search && /\.(png|jpe?g|svg|webp|ico|webmanifest|json|js|css|woff2?)$/i.test(url.pathname)) ||
    url.hostname === "fonts.googleapis.com" ||
    url.hostname === "fonts.gstatic.com" ||
    url.hostname === "cdn.jsdelivr.net";
  if (!cacheable) return; // Datos de Supabase y demás APIs: nunca se guardan.

  e.respondWith(
    caches.open(VER).then(c =>
      c.match(req).then(hit => {
        const net = fetch(req)
          .then(r => { if (r && (r.ok || r.type === "opaque")) c.put(req, r.clone()); return r; })
          .catch(() => hit);
        return hit || net;
      })
    )
  );
});

self.addEventListener("push",e=>{let d={};try{d=e.data.json()}catch(_){d={title:"Nexum",body:e.data?e.data.text():""}}
e.waitUntil(self.registration.showNotification(d.title||"Nexum",{body:d.body||"",icon:"icon-192.png",badge:"icon-192.png",tag:d.tag||undefined,renotify:!!d.tag,data:{url:d.url||"./"}}))});
self.addEventListener("notificationclick",e=>{e.notification.close();const u=new URL((e.notification.data&&e.notification.data.url)||"./",self.registration.scope).href;
e.waitUntil(self.clients.matchAll({type:"window",includeUncontrolled:true}).then(l=>{for(const c of l){if("focus" in c){c.postMessage({nx:"go",url:u});return c.focus()}}return self.clients.openWindow(u)}))});
