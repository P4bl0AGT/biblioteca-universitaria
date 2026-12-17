-- Consulta 1

SELECT
    l.titulo AS titulo_libro,
    l.anio_publicacion AS anio_publicacion,
    ed.nombre AS editorial
FROM libro AS l
INNER JOIN editorial AS ed
    ON ed.id_editorial = l.id_editorial
WHERE l.titulo ILIKE '%datos%'
ORDER BY l.anio_publicacion DESC, l.titulo ASC;

-- Consulta 2

SELECT
    l.titulo AS titulo_libro,
    c.nombre AS categoria,
    a.nombres || ' ' || a.apellidos AS autor
FROM libro AS l
INNER JOIN libro_categoria AS lc
    ON lc.id_libro = l.id_libro
INNER JOIN categoria AS c
    ON c.id_categoria = lc.id_categoria
INNER JOIN libro_autor AS la
    ON la.id_libro = l.id_libro
INNER JOIN autor AS a
    ON a.id_autor = la.id_autor
WHERE c.nombre ILIKE '%inteligencia%'
ORDER BY l.titulo ASC, a.apellidos ASC, a.nombres ASC;

-- Consulta 3

SELECT
    p.id_prestamo AS id_prestamo,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    ej.codigo_inventario AS codigo_ejemplar,
    p.fecha_vencimiento AS fecha_vencimiento
FROM prestamo AS p
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS ej
    ON ej.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
WHERE p.estado = 'Vencido'
ORDER BY p.fecha_vencimiento ASC, u.apellidos ASC;

-- Consulta 4

SELECT
    r.id_reserva AS id_reserva,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    ed.nombre AS editorial,
    r.fecha_expiracion AS fecha_expiracion
FROM reserva AS r
INNER JOIN usuario AS u
    ON u.id_usuario = r.id_usuario
INNER JOIN libro AS l
    ON l.id_libro = r.id_libro
INNER JOIN editorial AS ed
    ON ed.id_editorial = l.id_editorial
WHERE r.estado = 'Activa'
ORDER BY r.fecha_expiracion ASC, r.fecha_reserva ASC;

-- Consulta 5

SELECT
    ej.codigo_inventario AS codigo_ejemplar,
    l.titulo AS titulo_libro,
    ej.estado AS estado_ejemplar,
    ej.ubicacion AS ubicacion
FROM ejemplar AS ej
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
WHERE ej.estado = 'Mantenimiento'
   OR ej.estado = 'Dañado'
ORDER BY ej.estado ASC, ej.ubicacion ASC;

-- Consulta 6

SELECT
    l.titulo AS titulo_libro,
    ej.codigo_inventario AS codigo_ejemplar,
    ej.ubicacion AS ubicacion,
    ed.nombre AS editorial
FROM libro AS l
INNER JOIN ejemplar AS ej
    ON ej.id_libro = l.id_libro
INNER JOIN editorial AS ed
    ON ed.id_editorial = l.id_editorial
WHERE l.titulo ILIKE '%computación%'
  AND ej.estado = 'Disponible'
ORDER BY l.titulo ASC, ej.codigo_inventario ASC;

-- Consulta 7

SELECT
    m.id_multa AS id_multa,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    m.motivo AS motivo_multa,
    m.monto AS monto_pendiente,
    m.fecha_emision AS fecha_emision
FROM multa AS m
INNER JOIN prestamo AS p
    ON p.id_prestamo = m.id_prestamo
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS ej
    ON ej.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
WHERE m.estado_pago = 'Pendiente'
ORDER BY m.fecha_emision DESC, m.monto DESC;

-- Consulta 8

SELECT
    d.id_devolucion AS id_devolucion,
    l.titulo AS titulo_libro,
    u.nombres || ' ' || u.apellidos AS usuario,
    d.estado_ejemplar AS condicion_devuelta,
    d.fecha_devolucion AS fecha_devolucion
FROM devolucion AS d
INNER JOIN prestamo AS p
    ON p.id_prestamo = d.id_prestamo
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS ej
    ON ej.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
WHERE d.estado_ejemplar = 'Con desgaste'
   OR d.estado_ejemplar = 'Dañado leve'
ORDER BY d.fecha_devolucion DESC, d.estado_ejemplar ASC;

-- Consulta 9

SELECT
    p.id_prestamo AS id_prestamo,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    p.fecha_vencimiento AS fecha_vencimiento,
    CASE
        WHEN m.id_multa IS NULL THEN 'Sin multa registrada'
        ELSE m.estado_pago
    END AS estado_multa
FROM prestamo AS p
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS ej
    ON ej.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
LEFT JOIN multa AS m
    ON m.id_prestamo = p.id_prestamo
WHERE p.estado = 'Activo'
ORDER BY p.fecha_vencimiento ASC, l.titulo ASC;

-- Consulta 10

SELECT
    p.id_prestamo AS id_prestamo,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    p.fecha_vencimiento AS fecha_vencimiento,
    CASE
        WHEN m.id_multa IS NULL THEN 'Sin multa registrada'
        ELSE 'Multa registrada'
    END AS situacion_multa
FROM multa AS m
RIGHT JOIN prestamo AS p
    ON m.id_prestamo = p.id_prestamo
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS ej
    ON ej.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
WHERE p.estado = 'Vencido'
  AND m.id_multa IS NULL
ORDER BY p.fecha_vencimiento ASC, u.apellidos ASC;

-- Consulta 11

SELECT
    c.nombre AS categoria,
    l.titulo AS titulo_libro,
    r.id_reserva AS id_reserva_activa,
    r.fecha_expiracion AS fecha_expiracion,
    CASE
        WHEN r.id_reserva IS NULL THEN 'Sin reserva activa'
        ELSE 'Con reserva activa'
    END AS estado_reserva
FROM categoria AS c
INNER JOIN libro_categoria AS lc
    ON lc.id_categoria = c.id_categoria
INNER JOIN libro AS l
    ON l.id_libro = lc.id_libro
LEFT JOIN reserva AS r
    ON r.id_libro = l.id_libro
   AND r.estado = 'Activa'
WHERE c.nombre ILIKE '%sistemas%'
ORDER BY c.nombre ASC, l.titulo ASC;

-- Consulta 12

SELECT
    d.id_devolucion AS id_devolucion,
    u.nombres || ' ' || u.apellidos AS usuario,
    l.titulo AS titulo_libro,
    p.fecha_vencimiento AS fecha_vencimiento,
    d.fecha_devolucion AS fecha_devolucion,
    d.fecha_devolucion - p.fecha_vencimiento AS dias_retraso
FROM devolucion AS d
INNER JOIN prestamo AS p
    ON p.id_prestamo = d.id_prestamo
INNER JOIN usuario AS u
    ON u.id_usuario = p.id_usuario
INNER JOIN ejemplar AS ej
    ON ej.id_ejemplar = p.id_ejemplar
INNER JOIN libro AS l
    ON l.id_libro = ej.id_libro
WHERE p.estado = 'Devuelto'
  AND d.fecha_devolucion > p.fecha_vencimiento
ORDER BY dias_retraso DESC, d.fecha_devolucion DESC;
