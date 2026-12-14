-- Nueva versión de los textos legales (2026-12-14): la política de privacidad añade el aviso de que el entrenador
-- puede compartir con otros entrenadores datos de contexto de una temporada (sexo, tramos de peso/altura, semanas,
-- competiciones y minutos), sin nombre, club, salud ni contacto.
-- Debe coincidir con LEGAL_V de index.html. Se ejecuta DESPUÉS de publicar la web.
-- Efecto: se pide aceptar de nuevo las condiciones a todos los usuarios al entrar.
-- Para deshacer: volver a poner '2026-12-10'.
create or replace function public.nx_legal_version() returns text language sql immutable as $$ select '2026-12-14'::text $$;
alter function public.nx_legal_version() set search_path = public;
