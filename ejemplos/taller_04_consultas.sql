-- Consulta 1

SELECT
    p.estado AS estado_prestamo,
    COUNT(*) AS cantidad_prestamos,
    MIN(p.fecha_prestamo) AS primer_prestamo,
    MAX(p.fecha_prestamo) AS ultimo_prestamo
FROM prestamo AS p
GROUP BY p.estado
ORDER BY cantidad_prestamos DESC, p.estado ASC;

-- Consulta 2

SELECT
    u.id_usuario AS id_usuario,
    u.nombres || ' ' || u.apellidos AS usuario,
    COUNT(p.id_prestamo) AS total_prestamos,
    MAX(p.fecha_prestamo) AS ultimo_prestamo
FROM usuario AS u
INNER JOIN prestamo AS p
    ON p.id_usuario = u.id_usuario
WHERE u.estado = 'Activo'
GROUP BY u.id_usuario, u.nombres, u.apellidos
HAVING COUNT(p.id_prestamo) >= 2
ORDER BY total_prestamos DESC, ultimo_prestamo DESC, usuario ASC;

-- Consulta 3

SELECT
    l.id_libro AS id_libro,
    l.titulo AS titulo_libro,
    e.estado AS estado_ejemplar,
    COUNT(e.id_ejemplar) AS cantidad_ejemplares
FROM libro AS l
INNER JOIN ejemplar AS e
    ON e.id_libro = l.id_libro
WHERE e.estado IN ('Disponible', 'Mantenimiento', 'Dañado')
GROUP BY l.id_libro, l.titulo, e.estado
ORDER BY e.estado ASC, cantidad_ejemplares DESC, l.titulo ASC;

-- Consulta 4

SELECT
    e.ubicacion AS ubicacion,
    COUNT(e.id_ejemplar) AS total_ejemplares,
    MIN(e.fecha_adquisicion) AS adquisicion_mas_antigua,
    MAX(e.fecha_adquisicion) AS adquisicion_mas_reciente
FROM ejemplar AS e
WHERE e.fecha_adquisicion IS NOT NULL
GROUP BY e.ubicacion
ORDER BY adquisicion_mas_antigua ASC, e.ubicacion ASC;

-- Consulta 5

SELECT
    u.tipo_usuario AS tipo_usuario,
    COUNT(p.id_prestamo) AS prestamos_devueltos,
    AVG(d.fecha_devolucion - p.fecha_prestamo) AS promedio_dias_uso,
    MIN(d.fecha_devolucion - p.fecha_prestamo) AS minimo_dias_uso,
    MAX(d.fecha_devolucion - p.fecha_prestamo) AS maximo_dias_uso
FROM prestamo AS p
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN devolucion AS d
    ON d.id_prestamo = p.id_prestamo
WHERE p.estado = 'Devuelto'
GROUP BY u.tipo_usuario
ORDER BY promedio_dias_uso DESC, u.tipo_usuario ASC;

-- Consulta 6

SELECT
    u.id_usuario AS id_usuario,
    u.nombres || ' ' || u.apellidos AS usuario,
    COUNT(m.id_multa) AS multas_pendientes,
    SUM(m.monto) AS deuda_total_pendiente
FROM usuario AS u
INNER JOIN prestamo AS p
    ON p.id_usuario = u.id_usuario
INNER JOIN multa AS m
    ON m.id_prestamo = p.id_prestamo
WHERE m.estado_pago = 'Pendiente'
GROUP BY u.id_usuario, u.nombres, u.apellidos
HAVING SUM(m.monto) > (
    SELECT AVG(m2.monto)
    FROM multa AS m2
    WHERE m2.estado_pago = 'Pendiente'
)
ORDER BY deuda_total_pendiente DESC, multas_pendientes DESC, usuario ASC;

-- Consulta 7

SELECT
    l.id_libro AS id_libro,
    l.titulo AS titulo_libro,
    COUNT(DISTINCT r.id_reserva) AS reservas_activas,
    COUNT(DISTINCT e.id_ejemplar) AS ejemplares_disponibles
FROM libro AS l
INNER JOIN reserva AS r
    ON r.id_libro = l.id_libro
   AND r.estado = 'Activa'
LEFT JOIN ejemplar AS e
    ON e.id_libro = l.id_libro
   AND e.estado = 'Disponible'
GROUP BY l.id_libro, l.titulo
HAVING COUNT(DISTINCT r.id_reserva) > COUNT(DISTINCT e.id_ejemplar)
ORDER BY reservas_activas DESC, ejemplares_disponibles ASC, l.titulo ASC;

-- Consulta 8

SELECT
    'Prestamo' AS tipo_operacion,
    p.id_prestamo AS id_operacion,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    p.fecha_vencimiento AS fecha_limite
FROM prestamo AS p
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS e
    ON e.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = e.id_libro
WHERE p.estado IN ('Activo', 'Vencido')

UNION

SELECT
    'Reserva' AS tipo_operacion,
    r.id_reserva AS id_operacion,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    r.fecha_expiracion AS fecha_limite
FROM reserva AS r
INNER JOIN usuario AS u
    ON u.id_usuario = r.id_usuario
INNER JOIN libro AS l
    ON l.id_libro = r.id_libro
WHERE r.estado = 'Activa'
ORDER BY fecha_limite ASC, tipo_operacion ASC, usuario ASC;

-- Consulta 9

SELECT
    l.id_libro AS id_libro,
    l.titulo AS titulo_libro,
    ed.nombre AS editorial
FROM libro AS l
INNER JOIN editorial AS ed
    ON ed.id_editorial = l.id_editorial
WHERE l.titulo ILIKE '%datos%'
  AND EXISTS (
      SELECT 1
      FROM reserva AS r
      WHERE r.id_libro = l.id_libro
        AND r.estado = 'Activa'
  )
  AND EXISTS (
      SELECT 1
      FROM ejemplar AS e
      WHERE e.id_libro = l.id_libro
        AND e.estado = 'Disponible'
  )
ORDER BY l.titulo ASC, ed.nombre ASC;

-- Consulta 10

SELECT
    l.id_libro AS id_libro,
    l.titulo AS titulo_libro,
    COUNT(DISTINCT e.id_ejemplar) AS total_ejemplares,
    COUNT(DISTINCT p.id_prestamo) AS prestamos_historicos
FROM libro AS l
INNER JOIN libro_categoria AS lc
    ON lc.id_libro = l.id_libro
LEFT JOIN ejemplar AS e
    ON e.id_libro = l.id_libro
LEFT JOIN prestamo AS p
    ON p.id_ejemplar = e.id_ejemplar
WHERE lc.id_categoria = ANY (
    SELECT c.id_categoria
    FROM categoria AS c
    WHERE c.nombre ILIKE '%sistemas%'
)
GROUP BY l.id_libro, l.titulo
ORDER BY prestamos_historicos DESC, total_ejemplares DESC, l.titulo ASC;

-- Consulta 11

SELECT
    m.id_multa AS id_multa,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    m.monto AS monto_pendiente,
    m.fecha_emision AS fecha_emision
FROM multa AS m
INNER JOIN prestamo AS p
    ON p.id_prestamo = m.id_prestamo
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS e
    ON e.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = e.id_libro
WHERE m.estado_pago = 'Pendiente'
  AND m.monto > ALL (
      SELECT m2.monto
      FROM multa AS m2
      WHERE m2.estado_pago = 'Pagada'
  )
ORDER BY m.monto DESC, m.fecha_emision ASC, u.apellidos ASC;

-- Consulta 12

SELECT
    c.nombre AS categoria,
    COUNT(DISTINCT l.id_libro) AS titulos_con_reserva,
    COUNT(DISTINCT r.id_reserva) AS reservas_activas
FROM categoria AS c
INNER JOIN libro_categoria AS lc
    ON lc.id_categoria = c.id_categoria
INNER JOIN libro AS l
    ON l.id_libro = lc.id_libro
INNER JOIN reserva AS r
    ON r.id_libro = l.id_libro
   AND r.estado = 'Activa'
WHERE c.nombre ILIKE '%datos%'
   OR c.nombre ILIKE '%inteligencia%'
GROUP BY c.id_categoria, c.nombre
ORDER BY reservas_activas DESC, titulos_con_reserva DESC, c.nombre ASC;
