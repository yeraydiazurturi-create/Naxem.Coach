-- Nueva versión de los textos legales (2026-12-10): la política de privacidad menciona la ubicación opcional.
-- Debe coincidir con LEGAL_V de index.html. Se ejecuta DESPUÉS de publicar la web.
-- Efecto: se pide aceptar de nuevo las condiciones a todos los usuarios al entrar (lo ha aprobado Yeray).
-- Para deshacer: volver a poner '2026-11-15'.
create or replace function public.nx_legal_version() returns text language sql immutable as $$ select '2026-12-10'::text $$;
alter function public.nx_legal_version() set search_path = public;
