\set ON_ERROR_STOP on

BEGIN;
SET LOCAL search_path = public, pg_catalog;

\ir sql/01_esquema.sql
\ir sql/02_datos_demo.sql
\ir sql/03_ajustes_esquema.sql
\ir sql/04_funciones.sql
\ir sql/05_auditoria.sql
\ir sql/06_vistas.sql

COMMIT;
