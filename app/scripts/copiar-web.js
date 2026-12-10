// Copia la web (raíz del repo) a app/www para que Capacitor la empaquete.
const fs = require("fs"), path = require("path");
const raiz = path.join(__dirname, "..", ".."), www = path.join(__dirname, "..", "www");
const archivos = ["index.html", "manifest.webmanifest", "sw.js", "apple-touch-icon.png", "icon-192.png", "icon-512.png", "logo-nexum.png"];
fs.rmSync(www, { recursive: true, force: true });
fs.mkdirSync(www, { recursive: true });
for (const f of archivos) fs.copyFileSync(path.join(raiz, f), path.join(www, f));
console.log("Web copiada a app/www:", archivos.length, "archivos");
