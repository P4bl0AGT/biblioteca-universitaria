-- Taller 7. Tabla de auditoría, validaciones y triggers del anexo F.1.

CREATE TABLE public.auditoria_biblioteca (
    id_evento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tabla text NOT NULL CHECK (tabla IN ('prestamo','multa')),
    operacion text NOT NULL CHECK (operacion IN ('INSERT','UPDATE','DELETE')),
    id_registro integer NOT NULL,
    ocurrido_en timestamptz NOT NULL DEFAULT current_timestamp,
    usuario_sesion name NOT NULL,
    rol_efectivo name NOT NULL,
    ejecutor_funcion name NOT NULL,
    anterior jsonb,
    nuevo jsonb
);
REVOKE ALL ON public.auditoria_biblioteca FROM PUBLIC;



CREATE FUNCTION public.t7_validar_prestamo()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE
    v_u public.usuario %ROWTYPE;
    v_e public.ejemplar %ROWTYPE;
    f_usuario boolean := false;
    f_ejemplar boolean := false;
    f_fechas boolean := false;
    f_estado boolean := false;
    v_alta boolean := true;
    v_id_excluido integer := NULL;
BEGIN


IF TG_OP = 'UPDATE' THEN
    v_id_excluido := OLD.id_prestamo;
    v_alta := NEW.id_usuario IS DISTINCT FROM OLD.id_usuario
            OR NEW.id_ejemplar IS DISTINCT FROM OLD.id_ejemplar
            OR (OLD.estado = 'Devuelto' AND NEW.estado IN ('Activo','Vencido'));
END IF;
SELECT * INTO v_u FROM public.usuario WHERE id_usuario=NEW.id_usuario;
IF NOT FOUND THEN
    f_usuario := true;
    RAISE NOTICE 'T01: usuario inexistente o nulo';
ELSIF v_alta AND v_u.estado <> 'Activo' THEN
    f_usuario := true;
    RAISE NOTICE 'T01: usuario no Activo';
END IF;

IF v_alta THEN
    SELECT * INTO v_e FROM public.ejemplar
            WHERE id_ejemplar=NEW.id_ejemplar FOR UPDATE;
    ELSE
        SELECT * INTO v_e FROM public.ejemplar WHERE id_ejemplar=NEW.id_ejemplar;
    END IF;
    IF NOT FOUND THEN
        f_ejemplar := true;
        RAISE NOTICE 'T01: ejemplar inexistente o nulo';
    ELSIF v_alta THEN
        IF v_e.estado <> 'Disponible' THEN
            f_ejemplar := true;
            RAISE NOTICE 'T01: ejemplar no Disponible';
        END IF;
        IF EXISTS (SELECT 1 FROM public.prestamo p
                WHERE p.id_ejemplar=NEW.id_ejemplar
                        AND p.estado IN ('Activo','Vencido')
                        AND (v_id_excluido IS NULL OR p.id_prestamo<>v_id_excluido)) THEN
            f_ejemplar := true;
            RAISE NOTICE 'T01: ejemplar con otro prestamo abierto';
        END IF;
    END IF;
    IF NEW.fecha_prestamo IS NULL OR NEW.fecha_vencimiento IS NULL THEN
        f_fechas := true;
        RAISE NOTICE 'T01: ambas fechas son obligatorias';
    ELSIF NEW.fecha_vencimiento <= NEW.fecha_prestamo THEN
        f_fechas := true;
        RAISE NOTICE 'T01: vencimiento debe ser posterior al inicio';
    END IF;
    IF v_u.id_usuario IS NOT NULL AND NEW.fecha_prestamo < v_u.fecha_registro THEN
        f_fechas := true;
        RAISE NOTICE 'T01: inicio anterior al registro del usuario';
    END IF;
    IF v_e.fecha_adquisicion IS NOT NULL
                AND NEW.fecha_prestamo < v_e.fecha_adquisicion THEN
        f_fechas := true;
        RAISE NOTICE 'T01: inicio anterior a adquisicion del ejemplar';
    END IF;
    IF NEW.estado IS NULL OR NEW.estado NOT IN ('Activo','Vencido','Devuelto') THEN
        f_estado := true;
        RAISE NOTICE 'T01: estado de prestamo invalido';
    END IF;

        IF f_usuario OR f_ejemplar OR f_fechas OR f_estado THEN
            RAISE EXCEPTION USING ERRCODE='P0001',
                MESSAGE='T01: prestamo rechazado; revise todos los NOTICE anteriores';
    END IF;
    RAISE NOTICE 'T01: % validado por %', TG_OP, current_user;
    RETURN NEW;
END;
$fn$;
REVOKE ALL ON FUNCTION public.t7_validar_prestamo() FROM PUBLIC;
CREATE TRIGGER tr_t7_validar_prestamo
BEFORE INSERT OR UPDATE ON public.prestamo
FOR EACH ROW EXECUTE FUNCTION public.t7_validar_prestamo();


CREATE FUNCTION public.t7_validar_multa()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $fn$
DECLARE
    v_inicio date;
    f_prestamo boolean := false;
    f_monto boolean := false;
    f_motivo boolean := false;
    f_fechas boolean := false;
    f_pago boolean := false;
BEGIN
    SELECT fecha_prestamo INTO v_inicio FROM public.prestamo
    WHERE id_prestamo=NEW.id_prestamo;
    IF NOT FOUND THEN
        f_prestamo := true;
        RAISE NOTICE 'T02: prestamo inexistente o nulo';
    END IF;
    IF NEW.monto IS NULL OR NEW.monto <= 0 THEN
        f_monto := true;
        RAISE NOTICE 'T02: monto debe ser mayor que cero';
    END IF;
    IF NEW.motivo IS NULL OR btrim(NEW.motivo) = '' THEN
        f_motivo := true;
        RAISE NOTICE 'T02: motivo obligatorio, no vacio';
    END IF;
    IF NEW.fecha_emision IS NULL THEN
        f_fechas := true;
        RAISE NOTICE 'T02: fecha de emision obligatoria';
    ELSIF NEW.fecha_emision < v_inicio THEN
        f_fechas := true;
        RAISE NOTICE 'T02: emision anterior al prestamo';
    END IF;
    IF NEW.estado_pago IS NULL OR NEW.estado_pago NOT IN ('Pendiente','Pagada') THEN
        f_pago := true;
        RAISE NOTICE 'T02: estado de pago invalido';
    END IF;
    IF NEW.estado_pago = 'Pendiente' AND NEW.fecha_pago IS NOT NULL THEN
        f_pago := true;
        RAISE NOTICE 'T02: una multa Pendiente no lleva fecha de pago';
    END IF;
    IF NEW.estado_pago = 'Pagada' AND NEW.fecha_pago IS NULL THEN
        f_pago := true;
        RAISE NOTICE 'T02: una multa Pagada requiere fecha de pago';
    END IF;
    IF NEW.fecha_pago < NEW.fecha_emision THEN
        f_fechas := true;
        RAISE NOTICE 'T02: pago anterior a la emision';
    END IF;
    IF f_prestamo OR f_monto OR f_motivo OR f_fechas OR f_pago THEN
        RAISE EXCEPTION USING ERRCODE='P0001',
            MESSAGE='T02: multa rechazada; revise todos los NOTICE anteriores';
    END IF;
    RAISE NOTICE 'T02: % validado por %', TG_OP, current_user;
    RETURN NEW;
END;
$fn$;
REVOKE ALL ON FUNCTION public.t7_validar_multa() FROM PUBLIC;
CREATE TRIGGER tr_t7_validar_multa
BEFORE INSERT OR UPDATE ON public.multa
FOR EACH ROW EXECUTE FUNCTION public.t7_validar_multa();




CREATE FUNCTION public.t7_auditar_prestamo()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog
AS $fn$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW IS NOT DISTINCT FROM OLD THEN
        RETURN NEW;
    END IF;
    INSERT INTO public.auditoria_biblioteca
        (tabla,operacion,id_registro,usuario_sesion,rol_efectivo,
            ejecutor_funcion,anterior,nuevo)
    VALUES ('prestamo',TG_OP,
        CASE WHEN TG_OP='DELETE' THEN OLD.id_prestamo ELSE NEW.id_prestamo END,
        session_user,
        CASE WHEN current_setting('role')='none' THEN session_user
                        ELSE current_setting('role')::name END,
        current_user,
        CASE WHEN TG_OP='INSERT' THEN NULL ELSE to_jsonb(OLD) END,
        CASE WHEN TG_OP='DELETE' THEN NULL ELSE to_jsonb(NEW) END);
    RAISE NOTICE 'T03: % de prestamo auditado', TG_OP;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$fn$;
REVOKE ALL ON FUNCTION public.t7_auditar_prestamo() FROM PUBLIC;
CREATE TRIGGER tr_t7_prestamo_auditoria
AFTER INSERT OR UPDATE OR DELETE ON public.prestamo
FOR EACH ROW EXECUTE FUNCTION public.t7_auditar_prestamo();


CREATE FUNCTION public.t7_auditar_multa()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog
AS $fn$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW IS NOT DISTINCT FROM OLD THEN
        RETURN NEW;
    END IF;
    INSERT INTO public.auditoria_biblioteca
        (tabla,operacion,id_registro,usuario_sesion,rol_efectivo,
            ejecutor_funcion,anterior,nuevo)
    VALUES ('multa',TG_OP,
        CASE WHEN TG_OP='DELETE' THEN OLD.id_multa ELSE NEW.id_multa END,
        session_user,
        CASE WHEN current_setting('role')='none' THEN session_user
                        ELSE current_setting('role')::name END,
        current_user,
        CASE WHEN TG_OP='INSERT' THEN NULL ELSE to_jsonb(OLD) END,
        CASE WHEN TG_OP='DELETE' THEN NULL ELSE to_jsonb(NEW) END);
    RAISE NOTICE 'T04: % de multa auditado', TG_OP;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$fn$;
REVOKE ALL ON FUNCTION public.t7_auditar_multa() FROM PUBLIC;
CREATE TRIGGER tr_t7_auditar_multa
AFTER INSERT OR UPDATE OR DELETE ON public.multa
FOR EACH ROW EXECUTE FUNCTION public.t7_auditar_multa();


ALTER TRIGGER tr_t7_prestamo_auditoria ON public.prestamo
RENAME TO tr_t7_auditar_prestamo;
