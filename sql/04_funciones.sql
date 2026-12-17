-- Taller 6. Funciones reconstruidas del anexo E.2 del informe final.

CREATE OR REPLACE FUNCTION public.nombre_usuario(p_usuario integer)
RETURNS text
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_nombre text;
BEGIN

    IF p_usuario IS NULL THEN RAISE EXCEPTION 'Usuario nulo'; END IF;
    SELECT concat_ws(' ',u.nombres,u.apellidos) INTO v_nombre
    FROM public.usuario u WHERE u.id_usuario=p_usuario;
    IF NOT FOUND THEN RAISE EXCEPTION 'Usuario % inexistente',p_usuario; END IF;
    RETURN v_nombre;
END;
$fn$;
REVOKE ALL ON FUNCTION public.nombre_usuario(integer) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.dias_atraso(p_prestamo integer, p_corte date)
RETURNS integer
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_inicio date; v_fin date; v_dev date; v_estado text;
BEGIN

    IF p_prestamo IS NULL OR p_corte IS NULL THEN RAISE EXCEPTION 'Parametros nulos'; END IF;
    SELECT p.fecha_prestamo,p.fecha_vencimiento,d.fecha_devolucion,p.estado
    INTO v_inicio,v_fin,v_dev,v_estado FROM public.prestamo p
    LEFT JOIN public.devolucion d ON d.id_prestamo=p.id_prestamo
    WHERE p.id_prestamo=p_prestamo;
    IF NOT FOUND THEN RAISE EXCEPTION 'Prestamo inexistente'; END IF;
    IF p_corte<v_inicio THEN RAISE EXCEPTION 'Corte anterior al prestamo'; END IF;
    IF v_estado='Devuelto' AND v_dev IS NULL THEN RAISE EXCEPTION 'Prestamo devuelto sin devolucion'; END IF;
    RETURN greatest(0,least(p_corte,coalesce(v_dev,p_corte))-v_fin);
END;
$fn$;
REVOKE ALL ON FUNCTION public.dias_atraso(integer, date) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.deuda_usuario(p_usuario integer)
RETURNS numeric
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_deuda numeric;
BEGIN

        IF p_usuario IS NULL THEN RAISE EXCEPTION 'Usuario nulo'; END IF;
        IF NOT EXISTS(SELECT 1 FROM public.usuario u WHERE u.id_usuario=p_usuario)
        THEN RAISE EXCEPTION 'Usuario inexistente'; END IF;
        SELECT coalesce(sum(m.monto),0) INTO v_deuda
        FROM public.multa m JOIN public.prestamo p ON p.id_prestamo=m.id_prestamo
        WHERE p.id_usuario=p_usuario AND m.estado_pago='Pendiente';
        RETURN v_deuda;
    END;
    $fn$;
    REVOKE ALL ON FUNCTION public.deuda_usuario(integer) FROM PUBLIC;


    CREATE OR REPLACE FUNCTION public.registrar_prestamo(p_usuario integer, p_ejemplar integer, p_inicio date, p_vencimiento date)
    RETURNS void
    LANGUAGE plpgsql SECURITY INVOKER
    SET search_path = pg_catalog, public, pg_temp
    AS $fn$
    DECLARE v_usuario public.usuario %ROWTYPE; v_copia public.ejemplar %ROWTYPE;
        v_id integer;
    BEGIN

    IF p_usuario IS NULL OR p_ejemplar IS NULL OR p_inicio IS NULL OR p_vencimiento IS NULL
    THEN RAISE EXCEPTION 'Parametros obligatorios nulos'; END IF;
    IF p_vencimiento<=p_inicio THEN RAISE EXCEPTION 'Vencimiento debe ser posterior'; END IF;
    SELECT u.* INTO v_usuario FROM public.usuario u
    WHERE u.id_usuario=p_usuario FOR SHARE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Usuario inexistente'; END IF;
    IF v_usuario.estado<>'Activo' OR p_inicio<v_usuario.fecha_registro
    THEN RAISE EXCEPTION 'Usuario no habilitado o fecha anterior al registro'; END IF;
    SELECT e.* INTO v_copia FROM public.ejemplar e
    WHERE e.id_ejemplar=p_ejemplar FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Ejemplar inexistente'; END IF;
    IF v_copia.estado<>'Disponible' OR EXISTS(SELECT 1 FROM public.prestamo p
    WHERE p.id_ejemplar=p_ejemplar AND p.estado IN ('Activo','Vencido'))
    THEN RAISE EXCEPTION 'Ejemplar ocupado o no disponible'; END IF;
    IF v_copia.fecha_adquisicion IS NOT NULL AND p_inicio<v_copia.fecha_adquisicion
    THEN RAISE EXCEPTION 'Prestamo anterior a adquisicion'; END IF;

    IF EXISTS(SELECT 1 FROM public.prestamo p LEFT JOIN public.devolucion d
    ON d.id_prestamo=p.id_prestamo WHERE p.id_ejemplar=p_ejemplar
    AND (d.fecha_devolucion IS NULL OR d.fecha_devolucion>p_inicio OR p.fecha_prestamo>p_inicio))
    THEN RAISE EXCEPTION 'Cronologia previa incompatible'; END IF;
    INSERT INTO public.prestamo(fecha_prestamo,fecha_vencimiento,estado,id_usuario,id_ejemplar)
    VALUES(p_inicio,p_vencimiento,'Activo',p_usuario,p_ejemplar) RETURNING id_prestamo INTO v_id;
    UPDATE public.ejemplar SET estado='Prestado' WHERE id_ejemplar=p_ejemplar;
    RAISE NOTICE 'Prestamo % registrado; ejemplar % Prestado',v_id,p_ejemplar;

END;
$fn$;
REVOKE ALL ON FUNCTION public.registrar_prestamo(integer, integer, date, date) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.registrar_devolucion(p_prestamo integer, p_fecha date, p_fisico text, p_destino text, p_observacion text)
RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_p public.prestamo %ROWTYPE; v_e integer;
BEGIN

IF p_prestamo IS NULL OR p_fecha IS NULL OR p_fisico IS NULL OR p_destino IS NULL
THEN RAISE EXCEPTION 'Parametros obligatorios nulos'; END IF;
IF btrim(p_fisico)='' OR length(p_fisico)>20 OR length(p_observacion)>200
THEN RAISE EXCEPTION 'Descripcion fisica u observacion invalida'; END IF;
IF p_destino NOT IN ('Disponible','Mantenimiento','Dañado')
    THEN RAISE EXCEPTION 'Destino de circulacion invalido'; END IF;
    SELECT p.id_ejemplar INTO v_e FROM public.prestamo p WHERE p.id_prestamo=p_prestamo;
    IF NOT FOUND THEN RAISE EXCEPTION 'Prestamo inexistente'; END IF;
    PERFORM 1 FROM public.ejemplar e WHERE e.id_ejemplar=v_e FOR UPDATE;
    SELECT p.* INTO v_p FROM public.prestamo p WHERE p.id_prestamo=p_prestamo FOR UPDATE;
    IF v_p.estado NOT IN ('Activo','Vencido') OR EXISTS(SELECT 1 FROM public.devolucion d WHERE d. id_prestamo=p_prestamo)
    THEN RAISE EXCEPTION 'Devolucion duplicada o prestamo cerrado'; END IF;
    IF p_fecha<v_p.fecha_prestamo THEN RAISE EXCEPTION 'Devolucion anterior al prestamo'; END IF;
    INSERT INTO public.devolucion(fecha_devolucion,estado_ejemplar,observacion,id_prestamo)
    VALUES(p_fecha,p_fisico,p_observacion,p_prestamo);
    UPDATE public.prestamo SET estado='Devuelto' WHERE id_prestamo=p_prestamo;
    UPDATE public.ejemplar SET estado=p_destino WHERE id_ejemplar=v_e;
    RAISE NOTICE 'Prestamo % devuelto; fisico %, circulacion %',p_prestamo,p_fisico,p_destino;
END;
$fn$;
REVOKE ALL ON FUNCTION public.registrar_devolucion(integer, date, text, text, text) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.pagar_multa(p_multa integer, p_fecha date)
RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_m public.multa %ROWTYPE;
BEGIN

    IF p_multa IS NULL OR p_fecha IS NULL THEN RAISE EXCEPTION 'Parametros nulos'; END IF;
    SELECT m.* INTO v_m FROM public.multa m WHERE m.id_multa=p_multa FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Multa inexistente'; END IF;
    IF v_m.estado_pago<>'Pendiente' THEN RAISE EXCEPTION 'Multa ya pagada'; END IF;
    IF p_fecha<v_m.fecha_emision THEN RAISE EXCEPTION 'Pago anterior a emision'; END IF;
    UPDATE public.multa SET estado_pago='Pagada',fecha_pago=p_fecha WHERE id_multa=p_multa;
    RAISE NOTICE 'Multa % pagada: %',p_multa,v_m.monto;
END;
$fn$;
REVOKE ALL ON FUNCTION public.pagar_multa(integer, date) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.ejemplares_disponibles(p_titulo text, p_categoria integer)
RETURNS TABLE(id_ejemplar integer, titulo text, codigo text)
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
BEGIN

    IF p_categoria IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.categoria c WHERE c.id_categoria= p_categoria)
    THEN RAISE EXCEPTION 'Categoria inexistente'; END IF;
    RETURN QUERY SELECT e.id_ejemplar,l.titulo::text,e.codigo_inventario::text
    FROM public.ejemplar e JOIN public.libro l ON l.id_libro=e.id_libro
    WHERE e.estado='Disponible' AND (p_titulo IS NULL OR l.titulo ILIKE ' %'||p_titulo||' %')
    AND (p_categoria IS NULL OR EXISTS(SELECT 1 FROM public.libro_categoria lc
    WHERE lc.id_libro=l.id_libro AND lc.id_categoria=p_categoria))
    AND NOT EXISTS(SELECT 1 FROM public.prestamo p WHERE p.id_ejemplar=e.id_ejemplar AND p.estado IN ('Activo','Vencido'))
    ORDER BY e.id_ejemplar;
END;
$fn$;
REVOKE ALL ON FUNCTION public.ejemplares_disponibles(text, integer) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.prestamos_vencidos(p_corte date)
RETURNS TABLE(id_prestamo integer, id_usuario integer, dias integer)
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
BEGIN

    IF p_corte IS NULL THEN RAISE EXCEPTION 'Corte nulo'; END IF;
    RETURN QUERY SELECT p.id_prestamo,p.id_usuario,p_corte-p.fecha_vencimiento
    FROM public.prestamo p LEFT JOIN public.devolucion d ON d.id_prestamo=p.id_prestamo
    WHERE p.fecha_prestamo<=p_corte AND p.fecha_vencimiento<p_corte
    AND (d.id_devolucion IS NULL OR d.fecha_devolucion>p_corte)
    ORDER BY p.id_prestamo;
END;
$fn$;
REVOKE ALL ON FUNCTION public.prestamos_vencidos(date) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.multas_pendientes(p_usuario integer)
RETURNS TABLE(id_multa integer, monto numeric, fecha_emision date)
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
BEGIN

    IF p_usuario IS NULL THEN RAISE EXCEPTION 'Usuario nulo'; END IF;
    IF NOT EXISTS(SELECT 1 FROM public.usuario u WHERE u.id_usuario=p_usuario)
    THEN RAISE EXCEPTION 'Usuario inexistente'; END IF;
    RETURN QUERY SELECT m.id_multa,m.monto,m.fecha_emision FROM public.multa m
    JOIN public.prestamo p ON p.id_prestamo=m.id_prestamo
    WHERE p.id_usuario=p_usuario AND m.estado_pago='Pendiente' ORDER BY m.id_multa;
END;
$fn$;
REVOKE ALL ON FUNCTION public.multas_pendientes(integer) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.reservas_disponibilidad(p_libro integer, p_corte date)
RETURNS TABLE(id_reserva integer, id_usuario integer, disponibles bigint)
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
BEGIN

    IF p_libro IS NULL OR p_corte IS NULL THEN RAISE EXCEPTION 'Parametros nulos'; END IF;
    IF NOT EXISTS(SELECT 1 FROM public.libro l WHERE l.id_libro=p_libro)
    THEN RAISE EXCEPTION 'Libro inexistente'; END IF;
    RETURN QUERY SELECT r.id_reserva,r.id_usuario,
    (SELECT count(*) FROM public.ejemplar e WHERE e.id_libro=p_libro
    AND e.estado='Disponible' AND NOT EXISTS(SELECT 1 FROM public.prestamo p
    WHERE p.id_ejemplar=e.id_ejemplar AND p.estado IN ('Activo','Vencido')))
    FROM public.reserva r WHERE r.id_libro=p_libro AND r.estado='Activa'
    AND r.fecha_reserva<=p_corte AND r.fecha_expiracion>=p_corte ORDER BY r.fecha_reserva,r. id_reserva;
END;
$fn$;
REVOKE ALL ON FUNCTION public.reservas_disponibilidad(integer, date) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.expirar_reservas(p_corte date)
RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_id integer; v_total integer:=0;
BEGIN

IF p_corte IS NULL THEN RAISE EXCEPTION 'Corte nulo'; END IF;
FOR v_id IN UPDATE public.reserva r SET estado='Expirada'
WHERE r.estado='Activa' AND r.fecha_expiracion<p_corte RETURNING r.id_reserva
LOOP
    v_total:=v_total+1;
    RAISE NOTICE 'Reserva % expirada',v_id;
END LOOP;
RAISE NOTICE 'Total reservas expiradas: %',v_total;
END;
$fn$;
REVOKE ALL ON FUNCTION public.expirar_reservas(date) FROM PUBLIC;


CREATE OR REPLACE FUNCTION public.actualizar_vencidos(p_corte date)
RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE v_total integer;
BEGIN

    IF p_corte IS NULL THEN RAISE EXCEPTION 'Corte nulo'; END IF;
    UPDATE public.prestamo p SET estado='Vencido'
    WHERE p.estado='Activo' AND p.fecha_vencimiento<p_corte
    AND NOT EXISTS(SELECT 1 FROM public.devolucion d WHERE d.id_prestamo=p.id_prestamo);
    GET DIAGNOSTICS v_total=ROW_COUNT;
    IF v_total=0 THEN RAISE NOTICE 'Sin prestamos por actualizar';
    ELSE RAISE NOTICE 'Prestamos marcados Vencido: %',v_total; END IF;
END;
$fn$;
REVOKE ALL ON FUNCTION public.actualizar_vencidos(date) FROM PUBLIC;
