-- Talleres 6 y 7. Perfiles opcionales para una base dedicada.
-- Ejecutar como propietario de las tablas y con permiso para administrar roles.
-- Los perfiles de grupo se crean sin LOGIN ni contraseña.
\set ON_ERROR_STOP on

BEGIN;

DO $roles$
DECLARE
    perfil text;
BEGIN
    FOREACH perfil IN ARRAY ARRAY[
        'rol_admin_biblioteca', 'rol_catalogacion', 'rol_circulacion',
        'rol_cobranza', 'rol_reportes'
    ]
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = perfil) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', perfil);
        ELSIF EXISTS (
            SELECT 1
            FROM pg_catalog.pg_roles
            WHERE rolname = perfil AND (rolcanlogin OR rolsuper OR rolcreaterole OR rolcreatedb)
        ) THEN
            RAISE EXCEPTION 'El nombre % ya pertenece a un rol con otros privilegios', perfil;
        END IF;
    END LOOP;
END;
$roles$;

DO $database$
BEGIN
    EXECUTE format('REVOKE ALL ON DATABASE %I FROM PUBLIC', current_database());
    EXECUTE format(
        'GRANT CONNECT ON DATABASE %I TO rol_admin_biblioteca, rol_catalogacion, rol_circulacion, rol_cobranza, rol_reportes',
        current_database()
    );
END;
$database$;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public
    TO rol_admin_biblioteca, rol_catalogacion, rol_circulacion, rol_cobranza, rol_reportes;

-- La auditoría y las vistas conservan permisos propios. Estas listas se limitan
-- a las 12 tablas iniciales del proyecto.
GRANT SELECT, INSERT, UPDATE ON
    public.editorial, public.autor, public.categoria, public.usuario, public.libro,
    public.ejemplar, public.libro_autor, public.libro_categoria, public.prestamo,
    public.devolucion, public.reserva, public.multa
    TO rol_admin_biblioteca;
GRANT USAGE ON SEQUENCE
    public.editorial_id_editorial_seq, public.autor_id_autor_seq,
    public.categoria_id_categoria_seq, public.usuario_id_usuario_seq,
    public.libro_id_libro_seq, public.ejemplar_id_ejemplar_seq,
    public.prestamo_id_prestamo_seq, public.devolucion_id_devolucion_seq,
    public.reserva_id_reserva_seq, public.multa_id_multa_seq
    TO rol_admin_biblioteca;
GRANT SELECT, INSERT, UPDATE ON
    public.editorial, public.autor, public.categoria, public.libro, public.ejemplar,
    public.libro_autor, public.libro_categoria
    TO rol_catalogacion;
GRANT USAGE ON SEQUENCE
    public.editorial_id_editorial_seq, public.autor_id_autor_seq,
    public.categoria_id_categoria_seq, public.libro_id_libro_seq, public.ejemplar_id_ejemplar_seq
    TO rol_catalogacion;

GRANT SELECT ON
    public.usuario, public.libro, public.ejemplar, public.prestamo, public.devolucion,
    public.reserva, public.categoria, public.libro_categoria
    TO rol_circulacion;
GRANT INSERT ON public.prestamo, public.devolucion, public.reserva TO rol_circulacion;
GRANT UPDATE ON public.prestamo, public.ejemplar, public.reserva TO rol_circulacion;
GRANT UPDATE (estado) ON public.usuario TO rol_circulacion;
GRANT USAGE ON SEQUENCE
    public.prestamo_id_prestamo_seq, public.devolucion_id_devolucion_seq,
    public.reserva_id_reserva_seq
    TO rol_circulacion;

GRANT SELECT ON public.usuario, public.prestamo, public.multa TO rol_cobranza;
GRANT UPDATE (estado_pago, fecha_pago) ON public.multa TO rol_cobranza;
GRANT SELECT ON
    public.editorial, public.autor, public.categoria, public.usuario, public.libro,
    public.ejemplar, public.libro_autor, public.libro_categoria, public.prestamo,
    public.devolucion, public.reserva, public.multa
    TO rol_reportes;

GRANT SELECT ON public.auditoria_biblioteca TO rol_admin_biblioteca, rol_reportes;
GRANT SELECT ON public.v_t7_circulacion TO rol_admin_biblioteca, rol_circulacion, rol_reportes;
GRANT SELECT ON public.v_t7_deuda_lectores TO rol_admin_biblioteca, rol_cobranza, rol_reportes;

-- Permisos de ejecución del anexo E.3.
GRANT EXECUTE ON FUNCTION public.nombre_usuario(integer) TO rol_admin_biblioteca, rol_circulacion, rol_cobranza, rol_reportes;
GRANT EXECUTE ON FUNCTION public.dias_atraso(integer, date) TO rol_admin_biblioteca, rol_circulacion, rol_reportes;
GRANT EXECUTE ON FUNCTION public.deuda_usuario(integer) TO rol_admin_biblioteca, rol_cobranza, rol_reportes;
GRANT EXECUTE ON FUNCTION public.registrar_prestamo(integer, integer, date, date) TO rol_admin_biblioteca, rol_circulacion;
GRANT EXECUTE ON FUNCTION public.registrar_devolucion(integer, date, text, text, text) TO rol_admin_biblioteca, rol_circulacion;
GRANT EXECUTE ON FUNCTION public.pagar_multa(integer, date) TO rol_admin_biblioteca, rol_cobranza;
GRANT EXECUTE ON FUNCTION public.ejemplares_disponibles(text, integer) TO rol_admin_biblioteca, rol_circulacion, rol_reportes;
GRANT EXECUTE ON FUNCTION public.prestamos_vencidos(date) TO rol_admin_biblioteca, rol_circulacion , rol_reportes;
GRANT EXECUTE ON FUNCTION public.multas_pendientes(integer) TO rol_admin_biblioteca, rol_cobranza, rol_reportes;
GRANT EXECUTE ON FUNCTION public.reservas_disponibilidad(integer, date) TO rol_admin_biblioteca, rol_circulacion, rol_reportes;
GRANT EXECUTE ON FUNCTION public.expirar_reservas(date) TO rol_admin_biblioteca, rol_circulacion;
GRANT EXECUTE ON FUNCTION public.actualizar_vencidos(date) TO rol_admin_biblioteca, rol_circulacion;

COMMIT;
