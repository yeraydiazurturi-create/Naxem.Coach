# Visadus · apps para tiendas (Capacitor)

Dos apps nativas que envuelven la web actual (misma base de datos y mismos usuarios):

| App | Carpeta | ID | Nombre en tienda | Web que empaqueta |
|---|---|---|---|---|
| Atletas | `app/atletas` | `app.visadus.atletas` | Visadus Athletes | `atletas.html` |
| Entrenadores | `app/entrenadores` | `app.visadus.coach` | Visadus Coach | `entrenadores.html` |

Los IDs son definitivos en cuanto crees la ficha en las tiendas: cámbialos ANTES si no te gustan (`capacitor.config.json` de cada carpeta).

## Preparar (en un Mac con Xcode y Android Studio, Node 22+)
```
cd app && npm install
node scripts/preparar.js atletas        # copia la web, crea android/ e ios/ y sincroniza
node scripts/preparar.js entrenadores
cd atletas && npx cap open ios          # o android
```
Tras cada cambio en `index.html`: `python3 tools/generar-apps.py` y de nuevo `node scripts/copiar-web.js <app>` + `npx cap sync`.
`android/` e `ios/` no se suben al repositorio hasta que estén probados; se generan con el script.

## Pagos
Dentro de la app nativa, la función `nxNativeGuard()` (index.html) bloquea las llamadas de pago (create-checkout premium/portal/plan, coach-billing change/checkout/portal, stripe-connect onboard/dashboard) y muestra «Gestiona tu plan y tus pagos desde la web: visadus.com». En el navegador no cambia nada. Los botones siguen visibles: falta ocultarlos y poner texto neutro (Apple no permite ni dirigir a pagos externos en algunos casos: revisar la regla 3.1.1/3.1.3 antes de enviar).

## Pendiente antes de enviar a revisión
1. Borrado de cuenta dentro de la app (obligatorio en Apple): hoy NO existe ninguna función de borrado en la base de datos. Hay que crear `client_delete_account` y su botón; las facturas se conservan anonimizadas por obligación fiscal.
2. Push nativas (APNs/FCM): el web push no funciona en el WebView de iOS.
3. Contraseña guardada (`nx_keep`) → llave de dispositivo (PR 6).
4. Cuentas de tienda (Apple Developer 99 USD/año, Google Play 25 USD) y firma.
5. Iconos y splash en todos los tamaños (`@capacitor/assets`), capturas, fichas, política de privacidad pública, cuestionario de datos de Apple/Google (salud).
6. Pruebas en dispositivo real.
