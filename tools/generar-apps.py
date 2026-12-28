#!/usr/bin/env python3
"""Genera entrenadores.html y atletas.html a partir de index.html.

iOS lee el icono y el nombre de la pantalla de inicio del HTML estático (no de lo que cambia JavaScript),
así que cada app necesita su propio HTML con esas etiquetas ya puestas. Ejecutar tras CADA cambio en index.html:
    python3 tools/generar-apps.py
"""
import re, pathlib, base64
raiz = pathlib.Path(__file__).resolve().parent.parent
src = (raiz / "index.html").read_text(encoding="utf-8")
APPS = {"entrenadores": ("coach", "Visadus Coach", "coach"), "atletas": ("client", "Visadus Athletes", "athletes")}
for slug, (rol, nombre, ico) in APPS.items():
    h = src
    def sub(a, b):
        global h
        assert h.count(a) == 1, a
        h = h.replace(a, b)
    sub("<title>Visadus · App para entrenadores y atletas</title>", f"<title>{nombre}</title>")
    # El icono va incrustado (data:) para que iOS lo lea aunque la web esté protegida o sin red.
    b64 = base64.b64encode((raiz / "icons" / f"{ico}-180.png").read_bytes()).decode()
    uri = "data:image/png;base64," + b64
    sub('<link rel="apple-touch-icon" href="apple-touch-icon.png"><link rel="icon" href="favicon.ico" sizes="any"><link rel="icon" type="image/png" sizes="32x32" href="favicon-32.png"><link rel="icon" type="image/png" sizes="48x48" href="favicon-48.png"><link rel="manifest" href="manifest.webmanifest">',
        f'<link rel="apple-touch-icon" sizes="180x180" href="{uri}"><link rel="icon" type="image/png" href="icons/{ico}-180.png"><link rel="manifest" href="manifest-{slug}.webmanifest"><script>window.NX_FIX="{slug}"</script>')
    sub('<meta name="apple-mobile-web-app-title" content="Visadus">', f'<meta name="apple-mobile-web-app-title" content="{nombre}">')
    (raiz / f"{slug}.html").write_text(h, encoding="utf-8")
    print(slug, len(h))
