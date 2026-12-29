// Copia la web (atletas.html o entrenadores.html) a app/<app>/www para que Capacitor la empaquete.
// Uso: node scripts/copiar-web.js atletas|entrenadores
const fs = require("fs"), path = require("path");
const app = process.argv[2];
if (!["atletas", "entrenadores"].includes(app)) { console.error("Uso: node scripts/copiar-web.js atletas|entrenadores"); process.exit(1); }
const raiz = path.join(__dirname, "..", ".."), www = path.join(__dirname, "..", app, "www");
fs.rmSync(www, { recursive: true, force: true });
fs.mkdirSync(path.join(www, "icons"), { recursive: true });
fs.copyFileSync(path.join(raiz, app + ".html"), path.join(www, "index.html"));
for (const f of ["manifest-" + app + ".webmanifest", "sw.js", "favicon.ico", "favicon-32.png", "favicon-48.png", "apple-touch-icon.png", "icon-192.png", "icon-512.png", "logo-visadus.png"]) fs.copyFileSync(path.join(raiz, f), path.join(www, f));
const ico = app === "atletas" ? "athletes" : "coach";
for (const t of ["180", "192", "512"]) fs.copyFileSync(path.join(raiz, "icons", ico + "-" + t + ".png"), path.join(www, "icons", ico + "-" + t + ".png"));
console.log("Web de " + app + " copiada a app/" + app + "/www");
