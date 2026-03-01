DROP TABLE detalle_diario_huespedes CASCADE CONSTRAINTS;
DROP TABLE reg_errores;

DROP SEQUENCE sq_error;
CREATE SEQUENCE sq_error;

--------------------------------------------------------
--  DDL for Table DETALLE_DIARIO_HUESPEDES
--------------------------------------------------------
CREATE TABLE detalle_diario_huespedes (
  id_huesped NUMBER(6) NOT NULL,
  nombre VARCHAR2(60) NOT NULL, 
  agencia VARCHAR2(40) NOT NULL, 
  alojamiento NUMBER(8) NOT NULL, 
  consumos NUMBER(8) NOT NULL,
  tours NUMBER(8) NOT NULL, 
  subtotal_pago NUMBER(8) NOT NULL,
  descuento_consumos NUMBER(8) NOT NULL,
  descuentos_agencia NUMBER(8) NOT NULL,
  total NUMBER(8) NOT NULL,
  CONSTRAINT pk_detalle PRIMARY KEY (id_huesped)
);

--------------------------------------------------------
--  DDL for Table REG_ERRORES
--------------------------------------------------------
CREATE TABLE reg_errores (
  id_error NUMBER NOT NULL,
  nomsubprograma varchar2(200) not null,
  msg_error VARCHAR2(300),
  CONSTRAINT pk_reg_errores PRIMARY KEY (id_error)
);
