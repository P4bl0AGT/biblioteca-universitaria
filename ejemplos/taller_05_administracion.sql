-- Cambios de datos del taller 5 y sus reservas de prueba. Se revierten al final.
\set ON_ERROR_STOP on

BEGIN;


-- Dos reservas vigentes para un titulo con una sola copia disponible:
-- solo la primera debe ser atendida (instruccion 5).
INSERT INTO reserva (fecha_reserva, fecha_expiracion, estado, id_usuario, id_libro)
VALUES
    (CURRENT_DATE, CURRENT_DATE + 14, 'Activa', 1, 3),
    (CURRENT_DATE, CURRENT_DATE + 14, 'Activa', 2, 3);

-- Inconsistencia de estado intencional: existe devolucion en buen estado y
-- ningun prestamo abierto para el ejemplar 9. La instruccion 7 la repara.
UPDATE ejemplar SET estado = 'Prestado' WHERE id_ejemplar = 9;

-- Casos antiguos cerrados para verificar ambos DELETE con filas efectivas.
INSERT INTO reserva (fecha_reserva, fecha_expiracion, estado, id_usuario, id_libro)
VALUES
    (CURRENT_DATE - 500, CURRENT_DATE - 490, 'Expirada', 1, 3),
    (CURRENT_DATE - 500, CURRENT_DATE - 490, 'Cancelada', 1, 3);

-- Instrucción 1
INSERT INTO usuario (rut, nombres, apellidos, correo, tipo_usuario, estado, fecha_registro)
SELECT 'DEMO-T5', 'Usuario de ingreso', 'Académico',
       'ingreso-taller5@example.invalid', 'Académico', 'Activo', DATE '2026-10-01'
WHERE NOT EXISTS (
    SELECT 1 FROM usuario AS u
    WHERE u.rut = 'DEMO-T5' OR u.correo = 'ingreso-taller5@example.invalid'
)
RETURNING id_usuario, rut, nombres, apellidos, estado;
-- Instrucción 2
INSERT INTO libro (titulo, anio_publicacion, edicion, idioma, id_editorial)
SELECT 'Introducción a la gestión de bibliotecas digitales', 2025, '1a edición', 'Español', e.id_editorial
FROM editorial AS e
WHERE e.nombre = 'Ediciones Campus Central'
  AND NOT EXISTS (
      SELECT 1 FROM libro AS l
      WHERE l.titulo = 'Introducción a la gestión de bibliotecas digitales'
  )
RETURNING id_libro, titulo, id_editorial;
-- Instrucción 3
INSERT INTO ejemplar (codigo_inventario, fecha_adquisicion, ubicacion, estado, observacion, id_libro)
SELECT 'INV-T5-2026-001', DATE '2026-10-01', 'Biblioteca Central - Adquisiciones',
       'Disponible', 'Ingreso de adquisición registrado en Taller 5.', l.id_libro
FROM libro AS l
WHERE l.titulo = 'Introducción a la gestión de bibliotecas digitales'
  AND NOT EXISTS (
      SELECT 1 FROM ejemplar AS e
      WHERE e.codigo_inventario = 'INV-T5-2026-001'
  )
RETURNING id_ejemplar, codigo_inventario, estado, id_libro;
-- Instrucción 4
WITH vencidos AS (
    SELECT p.id_prestamo, CURRENT_DATE - p.fecha_vencimiento AS dias_atraso
    FROM prestamo AS p
    WHERE p.estado = 'Activo'
      AND p.fecha_vencimiento < CURRENT_DATE
)
UPDATE prestamo AS p
SET estado = 'Vencido'
FROM vencidos AS v
WHERE p.id_prestamo = v.id_prestamo
RETURNING p.id_prestamo, p.estado, p.fecha_vencimiento, v.dias_atraso;
-- Instrucción 5
-- Atendida significa entrega: reserva, prestamo y ejemplar cambian juntos.
-- El plazo de 14 dias es una politica propuesta para este caso de estudio.
WITH reservas_bloqueadas AS MATERIALIZED (
    SELECT r.id_reserva, r.id_libro, r.id_usuario, r.fecha_reserva
    FROM reserva AS r
    JOIN usuario AS u ON u.id_usuario = r.id_usuario
    WHERE r.estado = 'Activa'
      AND r.fecha_reserva <= CURRENT_DATE
      AND r.fecha_expiracion >= CURRENT_DATE
      AND u.estado = 'Activo'
    ORDER BY r.id_libro, r.fecha_reserva, r.id_reserva
    FOR UPDATE OF r SKIP LOCKED
), copias_bloqueadas AS MATERIALIZED (
    SELECT e.id_ejemplar, e.id_libro
    FROM ejemplar AS e
    WHERE e.estado = 'Disponible'
      AND NOT EXISTS (
          SELECT 1 FROM prestamo AS p
          WHERE p.id_ejemplar = e.id_ejemplar
            AND p.estado IN ('Activo', 'Vencido')
      )
    ORDER BY e.id_libro, e.id_ejemplar
    FOR UPDATE OF e SKIP LOCKED
), stock AS (
    SELECT id_libro, COUNT(*) AS disponibles
    FROM copias_bloqueadas
    GROUP BY id_libro
), prioridades AS (
    SELECT r.id_reserva, r.id_libro, r.id_usuario,
           ROW_NUMBER() OVER (
               PARTITION BY r.id_libro ORDER BY r.fecha_reserva, r.id_reserva
           ) AS turno
    FROM reservas_bloqueadas AS r
), copias AS (
    SELECT e.id_ejemplar, e.id_libro,
           ROW_NUMBER() OVER (
               PARTITION BY e.id_libro ORDER BY e.id_ejemplar
           ) AS turno
    FROM copias_bloqueadas AS e
), asignaciones AS (
    SELECT p.id_reserva, p.id_libro, p.id_usuario, c.id_ejemplar, s.disponibles
    FROM prioridades AS p
    JOIN copias AS c ON c.id_libro = p.id_libro AND c.turno = p.turno
    JOIN stock AS s ON s.id_libro = p.id_libro
), prestamos_creados AS (
    INSERT INTO prestamo (fecha_prestamo, fecha_vencimiento, estado, id_usuario, id_ejemplar)
    SELECT CURRENT_DATE, CURRENT_DATE + 14, 'Activo', a.id_usuario, a.id_ejemplar
    FROM asignaciones AS a
    RETURNING id_prestamo, id_usuario, id_ejemplar
), copias_entregadas AS (
    UPDATE ejemplar AS e
    SET estado = 'Prestado'
    FROM prestamos_creados AS p
    WHERE e.id_ejemplar = p.id_ejemplar
    RETURNING e.id_ejemplar
)
UPDATE reserva AS r
SET estado = 'Atendida'
FROM asignaciones AS a
JOIN prestamos_creados AS p
  ON p.id_ejemplar = a.id_ejemplar AND p.id_usuario = a.id_usuario
JOIN copias_entregadas AS c ON c.id_ejemplar = a.id_ejemplar
WHERE r.id_reserva = a.id_reserva
RETURNING r.id_reserva, r.id_libro, r.estado, p.id_prestamo,
          a.id_ejemplar, a.disponibles AS stock_inicial;
-- Instrucción 6
WITH expiradas AS (
    SELECT r.id_reserva, CURRENT_DATE - r.fecha_expiracion AS dias_vencida
    FROM reserva AS r
    WHERE r.estado = 'Activa'
      AND r.fecha_expiracion < CURRENT_DATE
)
UPDATE reserva AS r
SET estado = 'Expirada'
FROM expiradas AS x
WHERE r.id_reserva = x.id_reserva
RETURNING r.id_reserva, r.estado, r.fecha_expiracion, x.dias_vencida;
-- Instrucción 7
UPDATE ejemplar AS e
SET estado = 'Disponible'
WHERE e.estado = 'Prestado'
  AND EXISTS (
      SELECT 1
      FROM prestamo AS p
      JOIN devolucion AS d ON d.id_prestamo = p.id_prestamo
      WHERE p.id_ejemplar = e.id_ejemplar
        AND p.estado = 'Devuelto'
        AND d.estado_ejemplar = 'Bueno'
        AND p.id_prestamo = (
            SELECT reciente.id_prestamo
            FROM prestamo AS reciente
            WHERE reciente.id_ejemplar = e.id_ejemplar
            ORDER BY reciente.fecha_prestamo DESC, reciente.id_prestamo DESC
            LIMIT 1
        )
  )
  AND NOT EXISTS (
      SELECT 1
      FROM prestamo AS pa
      WHERE pa.id_ejemplar = e.id_ejemplar
        AND pa.estado IN ('Activo', 'Vencido')
  )
RETURNING e.id_ejemplar, e.codigo_inventario, e.estado;
-- Instrucción 8
WITH candidatas AS (
    SELECT r.id_reserva, CURRENT_DATE - r.fecha_expiracion AS dias_retencion
    FROM reserva AS r
    WHERE r.estado = 'Expirada'
      AND r.fecha_expiracion < CURRENT_DATE - INTERVAL '1 year'
)
DELETE FROM reserva AS r
USING candidatas AS c
WHERE r.id_reserva = c.id_reserva
RETURNING r.id_reserva, r.estado, r.fecha_expiracion, c.dias_retencion;
-- Instrucción 9
DELETE FROM reserva AS r
WHERE r.estado = 'Cancelada'
  AND r.fecha_expiracion < CURRENT_DATE - INTERVAL '1 year'
RETURNING r.id_reserva, r.estado, r.fecha_expiracion;

ROLLBACK;
