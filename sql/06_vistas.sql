-- Taller 7. Vistas con permisos del invocador reconstruidas del anexo F.2.

CREATE VIEW public.v_t7_circulacion WITH (security_invoker=true) AS
SELECT p.id_prestamo,u.id_usuario,
    concat_ws(' ',u.nombres,u.apellidos) AS lector,
    l.titulo,e.codigo_inventario,p.estado AS estado_prestamo,
    p.fecha_prestamo,p.fecha_vencimiento,d.fecha_devolucion,
    greatest(0,least(current_date,coalesce(d.fecha_devolucion,current_date))
        -p.fecha_vencimiento) AS dias_atraso
FROM public.prestamo p
JOIN public.usuario u ON u.id_usuario=p.id_usuario
JOIN public.ejemplar e ON e.id_ejemplar=p.id_ejemplar
JOIN public.libro l ON l.id_libro=e.id_libro
LEFT JOIN public.devolucion d ON d.id_prestamo=p.id_prestamo;



CREATE VIEW public.v_t7_deuda_lectores WITH (security_invoker=true) AS
SELECT u.id_usuario,concat_ws(' ',u.nombres,u.apellidos) AS lector,
    count(m.id_multa) AS multas_pendientes,
    coalesce(sum(m.monto),0)::numeric AS deuda_pendiente
FROM public.usuario u
LEFT JOIN public.prestamo p ON p.id_usuario=u.id_usuario
LEFT JOIN public.multa m ON m.id_prestamo=p.id_prestamo
    AND m.estado_pago='Pendiente'
GROUP BY u.id_usuario,u.nombres,u.apellidos;

REVOKE ALL ON public.v_t7_circulacion,public.v_t7_deuda_lectores FROM PUBLIC;
