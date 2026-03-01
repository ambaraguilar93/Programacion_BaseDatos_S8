-- ---------------------------------------
-- Habilita la salida de mensajes por consola
-- ---------------------------------------
SET SERVEROUTPUT ON;

-- ---------------------------------------
-- Package que contiene funciones para calcular el monto total de tours
-- y una variable publica que almacena el monto calculado.
-- ---------------------------------------
CREATE OR REPLACE PACKAGE pkg_tours AS

   -- Variable pública opcional
   v_monto_tours NUMBER := 0;

    -- ---------------------------------------
    -- Funcion que calcula el total en dolares de los tours
    -- Retorna el total en dolares de los tours.
    -- ---------------------------------------
    FUNCTION fn_monto_tours (p_id_huesped NUMBER)
      RETURN NUMBER;

END pkg_tours;
/
-- ---------------------------------------
-- Body del package PKG_TOURS
-- Se implementan las funciones
-- ---------------------------------------
CREATE OR REPLACE PACKAGE BODY pkg_tours AS

   FUNCTION fn_monto_tours (p_id_huesped NUMBER)
      RETURN NUMBER
   IS
      -- Variable local para almacenar el total de tours
      v_total_tours NUMBER := 0;
   BEGIN
      -- Obtiene el valor del tour por el numero de personas
      SELECT NVL(SUM(t.valor_tour * ht.num_personas), 0)
      INTO v_total_tours
      FROM huesped_tour ht
      JOIN tour t ON ht.id_tour = t.id_tour
      WHERE ht.id_huesped = p_id_huesped;
      
      v_monto_tours := v_total_tours;

      RETURN v_total_tours;

   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         RETURN 0;
   END fn_monto_tours;

END pkg_tours;
/

-- ---------------------------------------
-- Funcion que retorna el nombre de la agencia del huesped.
-- Captura errores en caso de no encontrar un nombre.
-- ---------------------------------------
CREATE OR REPLACE FUNCTION fn_agencia_huesped (
    p_id_huesped NUMBER
) RETURN VARCHAR2
IS
    v_agencia agencia.nom_agencia%TYPE;
    v_error   VARCHAR2(300);
BEGIN

    SELECT a.nom_agencia
    INTO v_agencia
    FROM huesped h
    JOIN agencia a ON h.id_agencia = a.id_agencia
    WHERE h.id_huesped = p_id_huesped;

    RETURN v_agencia;

EXCEPTION
    WHEN OTHERS THEN
        v_error := SQLERRM;  

        INSERT INTO reg_errores (
            id_error,
            nomsubprograma,
            msg_error
        )
        VALUES (
            SQ_ERROR.NEXTVAL,
            'Error en la funcion FN AGENCIA al recuperar los consumos del cliente con id ' || p_id_huesped,
            v_error
        );

        RETURN 'NO REGISTRA AGENCIA';
END;
/
-- ---------------------------------------
-- Funcion que retorna el monto total de consumos de un huesped.
-- Captura errores en caso de no encontrar un monto de consumo y retorna 0.
-- ---------------------------------------
CREATE OR REPLACE FUNCTION fn_monto_consumos (p_id_huesped NUMBER)
   RETURN NUMBER
IS
   v_monto NUMBER := 0;
   v_error   VARCHAR2(300);
BEGIN
   SELECT NVL(monto_consumos,0)
   INTO v_monto
   FROM total_consumos
   WHERE id_huesped = p_id_huesped;

   RETURN v_monto;

EXCEPTION
    WHEN OTHERS THEN
        v_error := SQLERRM;  

        INSERT INTO reg_errores (
            id_error,
            nomsubprograma,
            msg_error
        )
        VALUES (
            SQ_ERROR.NEXTVAL,
            'Error en la funcion FN CONSUMOS al recuperar los consumos del cliente con id ' || p_id_huesped,
            v_error
        );

        RETURN 0;
END;
/
-- ---------------------------------------
-- Procedimiento que genera informe diario de huespedes que finalizan su estadia
-- ---------------------------------------
CREATE OR REPLACE PROCEDURE prc_cierre_diario (
    p_fecha_proceso   DATE,
    p_valor_dolar     NUMBER,
    p_desc_agencia    NUMBER,
    p_cargo_persona   NUMBER
)
IS
    -- ---------------------------------------
    -- Cursor de huespedes que terminan estadia
    -- ---------------------------------------
    CURSOR c_huespedes (p_fecha DATE) IS
    SELECT 
       h.id_huesped AS id_huesped,
       h.nom_huesped || ' ' || h.appat_huesped AS nombre,
       r.estadia,
       NVL(SUM(hab.valor_habitacion),0) +
       NVL(SUM(hab.valor_minibar),0) AS valor_diario
    FROM reserva r
    JOIN huesped h ON r.id_huesped = h.id_huesped
    LEFT JOIN detalle_reserva dr ON r.id_reserva = dr.id_reserva
    LEFT JOIN habitacion hab ON dr.id_habitacion = hab.id_habitacion
    WHERE ingreso + estadia = TRUNC(p_fecha)
    GROUP BY h.id_huesped, h.nom_huesped, h.appat_huesped, r.estadia;        

    -- ---------------------------------------
    -- Variables de calculo
    -- ---------------------------------------
    v_alojamiento NUMBER;
    v_consumos NUMBER;
    v_tours NUMBER;
    v_valor_personas NUMBER;
    v_subtotal NUMBER;
    v_desc_agencia NUMBER;
    v_total NUMBER;
    v_agencia VARCHAR2(50);
    v_desc_consumos NUMBER := 0;
    v_pct tramos_consumos.pct%TYPE;

BEGIN
    -- Limpieza de tablas
    DELETE FROM detalle_diario_huespedes;
    DELETE FROM reg_errores;
    COMMIT;
    
    -- ---------------------------------------
    -- Proceso por cada huesped
    -- ---------------------------------------
    FOR rec IN c_huespedes(p_fecha_proceso) LOOP
    
    v_alojamiento := rec.valor_diario * rec.estadia;
    v_consumos := fn_monto_consumos(rec.id_huesped);
    v_tours := pkg_tours.fn_monto_tours(rec.id_huesped) * p_valor_dolar;
    
    -- Obtención del porcentaje por tramo
        BEGIN
            SELECT pct
            INTO v_pct
            FROM tramos_consumos
            WHERE v_consumos BETWEEN vmin_tramo AND vmax_tramo;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
            v_pct := 0;
        END;
    
    v_desc_consumos := v_consumos * v_pct;
    v_valor_personas := p_cargo_persona / p_valor_dolar;
    v_subtotal := v_alojamiento + v_consumos + v_valor_personas;
    
    v_agencia := fn_agencia_huesped(rec.id_huesped);
    
    -- Descuento 12% solo si es Viajes Alberti
    IF UPPER(v_agencia) = 'VIAJES ALBERTI' THEN
        v_desc_agencia := v_subtotal * p_desc_agencia;
    ELSE
        v_desc_agencia := 0;
    END IF;

    -- Total final
    v_total := v_subtotal - v_desc_agencia - v_desc_consumos;
    
    -- Conversion a pesos
    v_alojamiento   := ROUND(v_alojamiento   * p_valor_dolar);
    v_consumos      := ROUND(v_consumos      * p_valor_dolar);
    v_valor_personas:= ROUND(v_valor_personas* p_valor_dolar);
    v_subtotal      := ROUND(v_subtotal      * p_valor_dolar);
    v_desc_agencia  := ROUND(v_desc_agencia  * p_valor_dolar);
    v_total         := ROUND(v_total         * p_valor_dolar);
    v_desc_consumos := ROUND(v_desc_consumos * p_valor_dolar);
    

    INSERT INTO detalle_diario_huespedes (
        id_huesped,
        nombre,
        agencia,
        alojamiento,
        consumos,
        tours,
        subtotal_pago,
        descuento_consumos,
        descuentos_agencia,
        total
    )
    VALUES (
        rec.id_huesped,
        rec.nombre,
        v_agencia,
        v_alojamiento,
        v_consumos,
        v_tours,
        v_subtotal,
        v_desc_consumos,
        v_desc_agencia,
        v_total
    );

    END LOOP;
    COMMIT;

END;
/

VARIABLE v_fecha_proceso VARCHAR2
VARIABLE v_valor_dolar NUMBER
VARIABLE v_desc_agencia NUMBER
VARIABLE v_cargo_persona NUMBER

BEGIN
   :v_fecha_proceso := TO_DATE('18/08/2021','DD/MM/YYYY');
   :v_valor_dolar := 915;
   :v_desc_agencia := 0.12;
   :v_cargo_persona := 35000;
END;
/

BEGIN
   prc_cierre_diario(:v_fecha_proceso, :v_valor_dolar, :v_desc_agencia, :v_cargo_persona);
END;
/



SELECT * FROM DETALLE_DIARIO_HUESPEDES
ORDER BY id_huesped;

SELECT * FROM reg_errores;




