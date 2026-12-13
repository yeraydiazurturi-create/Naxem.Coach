# posture-files · permitir que el entrenador suba las fotos de su atleta (PROPUESTA, no desplegada)

Cambio en la Edge Function `posture-files` (Supabase). Solo afecta a las acciones `upload` y `save`.
Hasta que se despliegue, en la sesión de tests la opción «Las hacemos juntos ahora» dará el error «solo el cliente puede subir sus fotos» y el atleta puede seguir haciéndolas solo.

Se añade, tras la función `mio(...)`:

```ts
  // atleta objetivo: el propio atleta (u/p) o, si llama su entrenador, el cliente indicado (solo si es suyo)
  async function objetivo(): Promise<string | null> {
    if (cid) return cid;
    const c = String(b.client || "");
    return (await mio(c)) ? c : null;
  }
```

Y en `upload` y `save` se sustituye `cid` por `tid`:

```ts
    if (act === "upload") {
      const tid = await objetivo();
      if (!tid) return J({ error: "sin acceso" }, 403);
      ...
      const path = `${tid}/${plane}-${crypto.randomUUID()}.jpg`;
    }
    if (act === "save") {
      const tid = await objetivo();
      if (!tid) return J({ error: "sin acceso" }, 403);
      // consent === true sigue siendo obligatorio (el entrenador lo marca en nombre del atleta tras su aceptación)
      // usar tid en: la expresión regular del path, name = path.slice(tid.length + 1), list(tid, ...),
      // las consultas a posture_photos (client_id = tid) y el upsert (client_id: tid)
    }
```

`list`, `kp` y `delete` no cambian. No hay cambios de tablas ni de bucket.
