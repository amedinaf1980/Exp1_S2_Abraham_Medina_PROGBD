------------------------------------------------------------------
-- LIMPIAR TABLA PARA EJECUTAR MUCHAS VECES EL PROCESO
------------------------------------------------------------------
BEGIN
   EXECUTE IMMEDIATE 'TRUNCATE TABLE usuario_clave';
END;
/

------------------------------------------------------------------
-- VARIABLE BIND PARA GUARDAR MES Y AÑO ACTUAL
------------------------------------------------------------------
VAR b_fecha VARCHAR2(6);
EXEC :b_fecha := TO_CHAR(SYSDATE,'MMYYYY');

DECLARE
    ----------------------------------------------------------------
    -- VARIABLES CON %TYPE PARA USAR LOS MISMOS TIPOS DE LA TABLA
    ----------------------------------------------------------------
    v_usuario      usuario_clave.nombre_usuario%TYPE;
    v_clave        usuario_clave.clave_usuario%TYPE;
    v_nombre_comp  usuario_clave.nombre_empleado%TYPE;

    v_anios        NUMBER;
    v_contador     NUMBER := 0;
    v_total        NUMBER;

BEGIN
    ----------------------------------------------------------------
    -- Cuento cuántos empleados hay para saber si el proceso termina bien
    ----------------------------------------------------------------
    SELECT COUNT(*)
    INTO v_total
    FROM empleado
    WHERE id_emp BETWEEN 100 AND 320;

    ----------------------------------------------------------------
    -- RECORRO TODOS LOS EMPLEADOS UNO POR UNO
    ----------------------------------------------------------------
    FOR reg IN (
        ----------------------------------------------------------------
        -- Obtengo los datos del empleado y su estado civil
        ----------------------------------------------------------------
        SELECT e.*,
               ec.nombre_estado_civil
        FROM empleado e
        JOIN estado_civil ec
          ON e.id_estado_civil = ec.id_estado_civil
        WHERE e.id_emp BETWEEN 100 AND 320
        ORDER BY e.id_emp
    ) LOOP

        --------------------------------------------------------------
        -- CALCULO LOS AÑOS QUE LLEVA TRABAJANDO
        --------------------------------------------------------------
        v_anios := TRUNC(MONTHS_BETWEEN(SYSDATE, reg.fecha_contrato)/12);

        --------------------------------------------------------------
        -- ARMO EL NOMBRE DE USUARIO SEGÚN LAS REGLAS
        --------------------------------------------------------------
        v_usuario :=
            LOWER(SUBSTR(reg.nombre_estado_civil,1,1)) ||
            UPPER(SUBSTR(reg.pnombre_emp,1,3)) ||
            LENGTH(reg.pnombre_emp) ||
            '*' ||
            SUBSTR(reg.sueldo_base,-1,1) ||
            reg.dvrun_emp ||
            v_anios;

        -- Si lleva menos de 10 años agrego una X
        IF v_anios < 10 THEN
            v_usuario := v_usuario || 'X';
        END IF;

        --------------------------------------------------------------
        -- PRIMERA PARTE DE LA CLAVE
        --------------------------------------------------------------
        v_clave :=
            SUBSTR(reg.numrun_emp,3,1) ||
            (EXTRACT(YEAR FROM reg.fecha_nac) + 2) ||
            LPAD(SUBSTR(reg.sueldo_base,-3,3) - 1,3,'0');

        --------------------------------------------------------------
        -- AGREGO LETRAS DEL APELLIDO SEGÚN ESTADO CIVIL
        --------------------------------------------------------------
        IF reg.nombre_estado_civil IN ('CASADO','ACUERDO DE UNION CIVIL') THEN
            v_clave := v_clave ||
                LOWER(SUBSTR(reg.appaterno_emp,1,2));

        ELSIF reg.nombre_estado_civil IN ('DIVORCIADO','SOLTERO') THEN
            v_clave := v_clave ||
                LOWER(SUBSTR(reg.appaterno_emp,1,1) ||
                      SUBSTR(reg.appaterno_emp,-1,1));

        ELSIF reg.nombre_estado_civil = 'VIUDO' THEN
            v_clave := v_clave ||
                LOWER(SUBSTR(reg.appaterno_emp,-3,2));

        ELSIF reg.nombre_estado_civil = 'SEPARADO' THEN
            v_clave := v_clave ||
                LOWER(SUBSTR(reg.appaterno_emp,-2,2));
        END IF;

        --------------------------------------------------------------
        -- PARTE FINAL DE LA CLAVE CON ID Y FECHA
        --------------------------------------------------------------
        v_clave := v_clave ||
                   reg.id_emp ||
                   :b_fecha;

        --------------------------------------------------------------
        -- JUNTO EL NOMBRE COMPLETO DEL EMPLEADO
        --------------------------------------------------------------
        v_nombre_comp :=
            reg.pnombre_emp || ' ' ||
            reg.appaterno_emp || ' ' ||
            reg.apmaterno_emp;

        --------------------------------------------------------------
        -- GUARDO EL USUARIO Y CLAVE EN LA TABLA
        --------------------------------------------------------------
        INSERT INTO usuario_clave
        VALUES(
            reg.id_emp,
            reg.numrun_emp,
            reg.dvrun_emp,
            v_nombre_comp,
            v_usuario,
            v_clave
        );

        --------------------------------------------------------------
        -- AUMENTO EL CONTADOR DE EMPLEADOS PROCESADOS
        --------------------------------------------------------------
        v_contador := v_contador + 1;

    END LOOP;

    --------------------------------------------------------------
    -- SI SE PROCESARON TODOS, CONFIRMO; SINO DESHAGO
    --------------------------------------------------------------
    IF v_contador = v_total THEN
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('PROCESO OK: '||v_contador||' empleados');
    ELSE
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR EN ITERACIONES');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR: '||SQLERRM);
END;
/

-- RESULTADO FINAL
SELECT * FROM usuario_clave
ORDER BY id_emp;