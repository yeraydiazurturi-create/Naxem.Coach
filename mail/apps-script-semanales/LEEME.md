> Versión con el diseño nuevo. Antes de activar, sube las imágenes nuevas de mail/img/ del repositorio (ya incluidas en el PR 74) a /mail/img/ de la web (sustituyen a las antiguas). El resto de pasos es igual.

# Correos semanales con Google Apps Script

1. Entra con tu cuenta de Gmail desde la que quieres enviar en https://script.google.com y pulsa **Nuevo proyecto**. Nómbralo "Visadus correos semanales".
2. Borra el contenido de `Code.gs` y pega el de `Code.gs` de esta carpeta. En **Configuración del proyecto** activa "Mostrar el archivo de manifiesto appsscript.json" y pega el contenido de `appsscript.json` (zona horaria Europe/Madrid).
3. En **Configuración del proyecto > Propiedades del script** crea `SUPABASE_ANON` (la clave `apikey` del primer módulo HTTP del escenario de Make "Correos semanales a atletas") y `WEEKLY_TOKEN` (el `p_token` de ese mismo módulo).
4. En `Code.gs` cambia `TU_EMAIL_PRUEBA` por tu correo. Con `MODO_PRUEBA = true` solo se envía a ti.
5. Ejecuta `enviarLunes` (acepta los permisos de Gmail y de conexión externa). Te llegará la prueba. Repite con los otros días si quieres verlos.
6. Cuando lo apruebes: pon `MODO_PRUEBA = false` y ejecuta `crearDisparadores` una vez. Para parar, ejecuta `borrarDisparadores`.

Notas: los disparadores de Google disparan dentro de la hora indicada (hasta ~15 min de margen). Gmail permite unos 500 correos al día en cuentas gratuitas. Las bajas se añaden en la tabla `weekly_optout` de Supabase.
