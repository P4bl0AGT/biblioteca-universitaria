-- Taller 5. Cambios de esquema de las instrucciones 10 a 12.
ALTER TABLE usuario
    ALTER COLUMN correo TYPE VARCHAR(150);
-- Instrucción 11
ALTER TABLE ejemplar
    ALTER COLUMN observacion TYPE VARCHAR(500);
-- Instrucción 12
-- chk_multa_pago_coherente conserva el dominio de estado_pago y su fecha.
ALTER TABLE multa
    DROP CONSTRAINT chk_multa_estado;
