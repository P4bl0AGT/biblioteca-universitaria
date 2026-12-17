\set ON_ERROR_STOP on

BEGIN;

DO $prueba$
DECLARE
    lector_id integer;
    copia integer;
    prestamo_prueba integer;
    multa_prueba integer;
BEGIN
    INSERT INTO public.usuario (rut, nombres, apellidos, correo, tipo_usuario, estado, fecha_registro)
    VALUES ('TEST-001', 'Lector', 'De prueba', 'test-001@example.invalid',
            'Estudiante', 'Activo', current_date)
    RETURNING id_usuario INTO lector_id;

    INSERT INTO public.ejemplar (codigo_inventario, fecha_adquisicion, estado, id_libro)
    SELECT 'TEST-001', current_date, 'Disponible', min(id_libro) FROM public.libro
    RETURNING id_ejemplar INTO copia;

    PERFORM public.registrar_prestamo(lector_id, copia, current_date, current_date + 7);
    SELECT id_prestamo INTO STRICT prestamo_prueba
    FROM public.prestamo WHERE id_ejemplar = copia AND estado = 'Activo';

    IF NOT EXISTS (
        SELECT 1 FROM public.ejemplar WHERE id_ejemplar = copia AND estado = 'Prestado'
    ) THEN
        RAISE EXCEPTION 'El alta del préstamo no cambió el estado del ejemplar';
    END IF;

    BEGIN
        INSERT INTO public.prestamo (fecha_prestamo, fecha_vencimiento, estado, id_usuario, id_ejemplar)
        VALUES (current_date, current_date + 7, 'Activo', lector_id, copia);
        RAISE EXCEPTION USING ERRCODE = 'ZX001', MESSAGE = 'Se aceptó un préstamo duplicado';
    EXCEPTION WHEN SQLSTATE 'P0001' THEN
        NULL;
    END;

    BEGIN
        INSERT INTO public.multa (motivo, monto, fecha_emision, estado_pago, id_prestamo)
        VALUES ('Monto inválido', -1, current_date, 'Pendiente', prestamo_prueba);
        RAISE EXCEPTION USING ERRCODE = 'ZX001', MESSAGE = 'Se aceptó una multa inválida';
    EXCEPTION WHEN SQLSTATE 'P0001' THEN
        NULL;
    END;

    INSERT INTO public.multa (motivo, monto, fecha_emision, estado_pago, id_prestamo)
    VALUES ('Multa de prueba', 800, current_date, 'Pendiente', prestamo_prueba)
    RETURNING id_multa INTO multa_prueba;

    IF NOT EXISTS (
        SELECT 1 FROM public.v_t7_deuda_lectores
        WHERE id_usuario = lector_id AND multas_pendientes = 1 AND deuda_pendiente = 800
    ) THEN
        RAISE EXCEPTION 'La vista no refleja la multa pendiente';
    END IF;

    PERFORM public.pagar_multa(multa_prueba, current_date);
    PERFORM public.registrar_devolucion(prestamo_prueba, current_date,
                                       'Bueno', 'Disponible', 'Prueba reversible');

    IF NOT EXISTS (
        SELECT 1 FROM public.v_t7_circulacion
        WHERE id_prestamo = prestamo_prueba AND estado_prestamo = 'Devuelto'
          AND fecha_devolucion = current_date
    ) OR NOT EXISTS (
        SELECT 1 FROM public.ejemplar WHERE id_ejemplar = copia AND estado = 'Disponible'
    ) OR public.deuda_usuario(lector_id) IS DISTINCT FROM 0::numeric THEN
        RAISE EXCEPTION 'Inconsistencia al pagar la multa o devolver el ejemplar';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.auditoria_biblioteca
        WHERE tabla = 'prestamo' AND operacion = 'INSERT' AND id_registro = prestamo_prueba
    ) OR NOT EXISTS (
        SELECT 1 FROM public.auditoria_biblioteca
        WHERE tabla = 'multa' AND operacion = 'UPDATE' AND id_registro = multa_prueba
          AND nuevo->>'estado_pago' = 'Pagada'
    ) THEN
        RAISE EXCEPTION 'Faltan eventos de auditoría';
    END IF;

    RAISE NOTICE 'Verificación correcta: préstamo, validaciones, devolución, multa, vistas y auditoría';
END;
$prueba$;

ROLLBACK;

SELECT 'OK_BIBLIOTECA' AS resultado;
