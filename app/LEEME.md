# Nexum · app para tiendas (Capacitor)

Envoltorio nativo de la web. La web sigue siendo `index.html` en la raíz (Netlify publica desde `main`); esta carpeta NO cambia la web publicada.

## Uso (en un Mac con Xcode y/o Android Studio)
```
cd app
npm install
npm run android   # copia la web, sincroniza y abre Android Studio
npm run ios       # copia la web, sincroniza y abre Xcode
```
Requiere Node 22+ (Capacitor 8). ID de la app: `app.nexum.coach` (cámbialo en `capacitor.config.json` antes de crear la ficha en las tiendas).

## Lo que ya está
- Proyectos `android/` e `ios/` generados.
- En la app nativa (`NXAPP` en index.html) se ocultan pagos y suscripciones: aparece «gestiona tu plan desde la web».

## Pendiente antes de enviar a revisión
1. **Contraseña guardada (`nx_keep`)**: sustituir por llave de sesión revocable (migración Supabase + PR; necesita permiso de Yeray).
2. **Push nativas**: en iOS el WebView no admite web push. Hace falta APNs/FCM, tabla de tokens y función de envío en Supabase (plugin `@capacitor/push-notifications` ya instalado).
3. **Cuentas de tienda**: Apple Developer (99 USD/año) y Google Play (25 USD, una vez).
4. Iconos y splash a todos los tamaños (`@capacitor/assets`), política de privacidad pública, borrado de cuenta dentro de la app (exigido por Apple), capturas y fichas.
5. Pruebas en dispositivo real.
