
-- Consultas de verificacion inicial
-- Estado actual de consumos
SELECT id_consumo, id_reserva, id_huesped, monto
FROM consumo
WHERE id_huesped IN (340003, 340004, 340006, 340008, 340009)
ORDER BY id_huesped ASC, id_consumo ASC;

-- Total actual por huesped
SELECT id_huesped, monto_consumos
FROM total_consumos
WHERE id_huesped IN (340003, 340004, 340006, 340008, 340009)
ORDER BY id_huesped ASC;

-- Trigger para mantener actualizado automaticamente el total de consumos
-- de cada huesped.
CREATE OR REPLACE TRIGGER trg_actualiza_total_consumos
AFTER INSERT OR UPDATE OR DELETE ON consumo
FOR EACH ROW
BEGIN

    -- INSERT
    IF INSERTING THEN
        UPDATE total_consumos
        SET monto_consumos = monto_consumos + :NEW.monto
        WHERE id_huesped = :NEW.id_huesped;

    -- UPDATE
    ELSIF UPDATING THEN
        UPDATE total_consumos
        SET monto_consumos = monto_consumos + (:NEW.monto - :OLD.monto)
        WHERE id_huesped = :NEW.id_huesped;

    -- DELETE
    ELSIF DELETING THEN
        UPDATE total_consumos
        SET monto_consumos = monto_consumos - :OLD.monto
        WHERE id_huesped = :OLD.id_huesped;

    END IF;

END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_id NUMBER;
BEGIN

    -- Genera el siguiente id 
    SELECT NVL(MAX(id_consumo),0) + 1
    INTO v_id
    FROM consumo;

    -- Suma el monto del nuevo consumo al total del huesped.
    INSERT INTO consumo (id_consumo, id_reserva, id_huesped, monto)
    VALUES (v_id, 1587, 340006, 150);
    DBMS_OUTPUT.PUT_LINE('Insert realizado');

    -- Resta el monto eliminado del total acumulado
    DELETE FROM consumo 
    WHERE id_consumo = 11473;
    DBMS_OUTPUT.PUT_LINE('Delete realizado');

    -- Ajusta el total segun la diferencia entre el nuevo monto y el anterios
    UPDATE consumo SET monto = 95 
    WHERE id_consumo = 10688;
    DBMS_OUTPUT.PUT_LINE('Update realizado');

    COMMIT;

END;
/

-- Ver estado despues
SELECT id_consumo, id_reserva, id_huesped, monto
FROM consumo
WHERE id_huesped IN (340003, 340004, 340006, 340008, 340009)
ORDER BY id_huesped, id_consumo;

-- Ver total del huesped 
SELECT id_huesped, monto_consumos
FROM total_consumos
WHERE id_huesped IN (340003, 340004, 340006, 340008, 340009)
ORDER BY id_huesped;








