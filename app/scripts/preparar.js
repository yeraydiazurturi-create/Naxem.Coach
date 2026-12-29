// Prepara el proyecto nativo de una app: npm install, copia la web y crea android/ e ios/ si no existen.
// Uso (en un Mac con Xcode y Android Studio): node scripts/preparar.js atletas|entrenadores
const { execSync } = require("child_process"), fs = require("fs"), path = require("path");
const app = process.argv[2];
if (!["atletas", "entrenadores"].includes(app)) { console.error("Uso: node scripts/preparar.js atletas|entrenadores"); process.exit(1); }
const dir = path.join(__dirname, "..", app), run = (c, cwd) => execSync(c, { cwd: cwd || dir, stdio: "inherit" });
execSync("node scripts/copiar-web.js " + app, { cwd: path.join(__dirname, ".."), stdio: "inherit" });
run("npm install");
for (const p of ["android", "ios"]) if (!fs.existsSync(path.join(dir, p))) run("npx cap add " + p);
run("npx cap sync");
console.log("Listo. Abre con: cd app/" + app + " && npx cap open ios   (o android)");
