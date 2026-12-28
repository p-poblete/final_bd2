CREATE DATABASE SportsClub;

CREATE TABLE miembros ( 
	id SERIAL PRIMARY KEY, 
	nombre VARCHAR(50) NOT NULL, 
	apellido_paterno VARCHAR(50) NOT NULL, 
	apellido_materno VARCHAR(50) NOT NULL, 
	dni VARCHAR(8) NOT NULL UNIQUE,
	telefono VARCHAR(9),
	correo VARCHAR(100),
	direccion VARCHAR(200),
	photo_path VARCHAR(255),
	fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
	status VARCHAR(20) DEFAULT 'Activo'
);

CREATE TABLE tipos_membresia (
	id SERIAL PRIMARY KEY,
	nombre VARCHAR(50) UNIQUE NOT NULL,
	meses INT NOT NULL,
	precio NUMERIC(10,2) NOT NULL
);

CREATE TABLE membresias (
    id SERIAL PRIMARY KEY,
    id_miembro INT REFERENCES miembros(id),
    id_tipo INT REFERENCES tipos_membresia(id),
    fecha_inicio DATE,
    fecha_fin DATE,
    precio NUMERIC(10,2),
	estado VARCHAR(20),
    fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE pagos (
	id SERIAL PRIMARY KEY,
	id_miembro INT REFERENCES miembros(id) ON DELETE CASCADE,
	id_membresia INT REFERENCES membresias(id) ON DELETE CASCADE,
	monto NUMERIC(10,2),
	fecha_pago TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
	metodo VARCHAR(50)
);

CREATE TABLE alertas (
	id SERIAL PRIMARY KEY,
	id_miembro INT REFERENCES miembros(id) ON DELETE CASCADE,
	mensaje TEXT,
	fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
	tipo VARCHAR(50),
	estado VARCHAR(20) DEFAULT 'Pendiente'
);

CREATE TABLE accesos (
    id_acceso SERIAL PRIMARY KEY,
    id_miembro INT NOT NULL REFERENCES miembros(id),
    fecha TIMESTAMP DEFAULT NOW(),
    resultado VARCHAR(20),
    motivo VARCHAR(200)
);

-- Datos ingresados

INSERT INTO tipos_membresia(nombre, meses, precio)
VALUES 
('Mensual', 1, 80),
('Trimestral', 3, 220),
('Semestral', 6, 430),
('Anual', 12, 820);

SELECT * FROM tipos_membresia;

-------------------
----- Indices -----
-------------------

-- fecha de vencimiento
CREATE INDEX idx_membresia_fecha_fin
ON membresias (fecha_fin);

-- estado
CREATE INDEX idx_membresia_estado
ON membresias (estado);

-------------------------
----- Transacciones -----
-------------------------

-- Renovar membresia

CREATE OR REPLACE FUNCTION renovar_membresia(
    p_id_miembro INT,
    p_id_tipo INT
)
RETURNS INT AS $$
DECLARE
    v_meses INT;
    v_precio NUMERIC(10,2);
    v_id_membresia INT;
    v_fecha_fin_actual DATE;
    v_nueva_fecha_fin DATE;
BEGIN
    -- Obtener meses y precio
    SELECT meses, precio
    INTO v_meses, v_precio
    FROM tipos_membresia
    WHERE id = p_id_tipo;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El tipo de membresía ID % no existe', p_id_tipo;
    END IF;

    SELECT id, fecha_fin
    INTO v_id_membresia, v_fecha_fin_actual
    FROM membresias
    WHERE id_miembro = p_id_miembro
    ORDER BY fecha_fin DESC
    LIMIT 1;

    -- No tiene membresía previa creamos una nueva
    IF v_id_membresia IS NULL THEN

        v_nueva_fecha_fin := CURRENT_DATE + (v_meses || ' months')::interval;

        INSERT INTO membresias(id_miembro, id_tipo, fecha_inicio, fecha_fin, precio, estado)
        VALUES (p_id_miembro, p_id_tipo, CURRENT_DATE, v_nueva_fecha_fin, v_precio, 'Pendiente')
        RETURNING id INTO v_id_membresia;

    ELSE
        -- Si tiene membresía previa, extender desde la fecha correcta
        IF v_fecha_fin_actual < CURRENT_DATE THEN
            v_nueva_fecha_fin := CURRENT_DATE + (v_meses || ' months')::interval;
        ELSE
            v_nueva_fecha_fin := v_fecha_fin_actual + (v_meses || ' months')::interval;
        END IF;

        INSERT INTO membresias(id_miembro, id_tipo, fecha_inicio, fecha_fin, precio, estado)
        VALUES (p_id_miembro, p_id_tipo, CURRENT_DATE, v_nueva_fecha_fin, v_precio, 'Pendiente')
        RETURNING id INTO v_id_membresia;
    END IF;

    -- Crear alerta
    INSERT INTO alertas(id_miembro, mensaje, tipo, estado)
    VALUES (
        p_id_miembro,
        'Renovación generada. Pago pendiente. La nueva fecha de fin será ' || v_nueva_fecha_fin,
        'Renovación',
        'Pendiente'
    );

    RETURN v_id_membresia;

EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'Error en renovación: %', SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- Pagar memebresia

CREATE OR REPLACE FUNCTION pagar_membresia(
    p_id_membresia INT,
    p_monto NUMERIC(10,2),
    p_metodo VARCHAR
)
RETURNS INT AS $$
DECLARE
    v_id_pago INT;
    v_id_miembro INT;
    v_estado_actual VARCHAR(20);
BEGIN

    SELECT id_miembro, estado
    INTO v_id_miembro, v_estado_actual
    FROM membresias
    WHERE id = p_id_membresia;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La membresía % no existe', p_id_membresia;
    END IF;

    INSERT INTO pagos(id_miembro, id_membresia, monto, metodo)
    VALUES (v_id_miembro, p_id_membresia, p_monto, p_metodo)
    RETURNING id INTO v_id_pago;

    IF v_estado_actual = 'Pendiente' THEN
        UPDATE membresias
        SET estado = 'Activo'
        WHERE id = p_id_membresia;
    END IF;

    INSERT INTO alertas(id_miembro, mensaje, tipo, estado)
    VALUES (
        v_id_miembro,
        'Pago registrado por S/. ' || p_monto || ' para la membresía ' || p_id_membresia,
        'Pago',
        'Generada'
    );

    RETURN v_id_pago;

EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'Error al registrar pago: %', SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- Registrar Nuevo Miembro

CREATE OR REPLACE FUNCTION registrar_nuevo_miembro(
    p_nombre VARCHAR,
    p_apellido_paterno VARCHAR,
    p_apellido_materno VARCHAR,
    p_dni VARCHAR,
    p_tipo_membresia INT,
    p_telefono VARCHAR DEFAULT NULL,
    p_correo VARCHAR DEFAULT NULL,
    p_direccion VARCHAR DEFAULT NULL,
    p_photo_path VARCHAR DEFAULT NULL
)
RETURNS INT AS $$
DECLARE
    v_id_miembro INT;
    v_id_membresia INT;
    v_meses INT;
    v_precio NUMERIC;
    v_fecha_fin DATE;
BEGIN
    -- Obtener meses y precio del tipo de membresía
    SELECT meses, precio INTO v_meses, v_precio
    FROM tipos_membresia
    WHERE id = p_tipo_membresia;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Tipo membresía % no existe', p_tipo_membresia;
    END IF;

    -- Crear miembro
    INSERT INTO miembros(nombre, apellido_paterno, apellido_materno, dni,
                         telefono, correo, direccion, photo_path)
    VALUES (p_nombre, p_apellido_paterno, p_apellido_materno, p_dni,
            p_telefono, p_correo, p_direccion, p_photo_path)
    RETURNING id INTO v_id_miembro;

    -- Calcular fecha fin
    v_fecha_fin := CURRENT_DATE + (v_meses || ' months')::interval;

    -- Crear membresía inicial
    INSERT INTO membresias(id_miembro, id_tipo, fecha_inicio, fecha_fin, precio, estado)
    VALUES (v_id_miembro, p_tipo_membresia, CURRENT_DATE, v_fecha_fin, v_precio, 'Pendiente')
    RETURNING id INTO v_id_membresia;

    -- Crear alerta
    INSERT INTO alertas(id_miembro, mensaje, tipo, estado)
    VALUES (
        v_id_miembro,
        'Nuevo miembro registrado. Membresía activa hasta ' || v_fecha_fin,
        'Registro',
        'Generada'
    );

    RETURN v_id_miembro;
END;
$$ LANGUAGE plpgsql;

-- uso

SELECT registrar_nuevo_miembro(
    'Carlos',
    'Ramírez',
    'Torres',
    '87454321',
    2,
    '987654321',
    'carlos@gmail.com',
    'Av. Lima 321',
    'fotos/carlos.jpg'
);

-- Renovar la membresia del miembro de ejemplo
SELECT renovar_membresia(
    (SELECT id FROM miembros WHERE dni = '87454321'),
    1
);

-- Pagar la membresia recien creada
SELECT pagar_membresia(
    (SELECT max(id) FROM membresias),
    80,
    'Efectivo'
);

-- Verificar Acceso

CREATE OR REPLACE FUNCTION verificar_acceso(p_id_miembro INT)
RETURNS TABLE(
    permitido BOOLEAN,
    estado VARCHAR,
    fecha_vencimiento DATE
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        (m.fecha_fin >= CURRENT_DATE AND lower(m.estado) = 'activo') AS permitido,
        m.estado,
        m.fecha_fin AS fecha_vencimiento
    FROM membresias m
    WHERE m.id_miembro = p_id_miembro
    ORDER BY m.fecha_fin DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- Procesar Accceso

CREATE OR REPLACE FUNCTION procesar_acceso(p_id_miembro INT)
RETURNS TABLE(
    permitido BOOLEAN,
    mensaje TEXT
) AS $$
DECLARE
    v_permitido BOOLEAN;
    v_estado VARCHAR;
    v_venc DATE;
BEGIN
    SELECT va.permitido, va.estado, va.fecha_vencimiento
    INTO v_permitido, v_estado, v_venc
    FROM verificar_acceso(p_id_miembro) AS va;

    IF v_permitido IS NULL THEN
        INSERT INTO accesos(id_miembro, resultado, motivo)
        VALUES (p_id_miembro, 'DENEGADO', 'Miembro sin membresía');

        RETURN QUERY SELECT FALSE, 'Acceso denegado: no tiene membresía registrada';
        RETURN;
    END IF;

    INSERT INTO accesos(id_miembro, resultado, motivo)
    VALUES (
        p_id_miembro,
        CASE WHEN v_permitido THEN 'PERMITIDO' ELSE 'DENEGADO' END,
        CASE 
            WHEN v_permitido THEN NULL
            WHEN lower(v_estado) = 'vencida' THEN 'Membresía vencida'
            WHEN lower(v_estado) = 'suspendida' THEN 'Membresía suspendida'
            ELSE 'Estado: ' || COALESCE(v_estado, 'Desconocido')
        END
    );

    IF v_permitido THEN
        RETURN QUERY SELECT TRUE, 'Acceso permitido';
    ELSE
        RETURN QUERY SELECT FALSE,
                     'Acceso denegado: estado=' || COALESCE(v_estado, 'N/A') ||
                     ', vence=' || COALESCE(v_venc::TEXT, 'N/A');
    END IF;
END;
$$ LANGUAGE plpgsql;

-------------------
----- Trigger -----
-------------------

-- trigger vencimiento

CREATE OR REPLACE FUNCTION generar_alertas_vencimiento()
RETURNS TRIGGER AS $$
DECLARE
    v_id_miembro INT := NEW.id_miembro;
    v_fecha_fin DATE := NEW.fecha_fin;
BEGIN
    -- Eliminar alertas automáticas duplicadas
    DELETE FROM alertas
    WHERE id_miembro = v_id_miembro
      AND tipo = 'Vencimientos';

    -- 1 día antes
    INSERT INTO alertas(id_miembro, mensaje, tipo, estado, fecha_creacion)
    VALUES (
        v_id_miembro,
        'Tu membresía se vence mañana (' || v_fecha_fin || ')',
        'Vencimiento',
        'Programada',
        v_fecha_fin - INTERVAL '1 day'
    );

    -- Día exacto
    INSERT INTO alertas(id_miembro, mensaje, tipo, estado, fecha_creacion)
    VALUES (
        v_id_miembro,
        'Tu membresía se vence hoy (' || v_fecha_fin || ')',
        'Vencimiento',
        'Programada',
        v_fecha_fin
    );

    -- 1 día después (estado vencida)
    INSERT INTO alertas(id_miembro, mensaje, tipo, estado, fecha_creacion)
    VALUES (
        v_id_miembro,
        'Tu membresía ha vencido el ' || v_fecha_fin,
        'Vencimiento',
        'Programada',
        v_fecha_fin + INTERVAL '1 day'
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_alertas_vencimiento
AFTER INSERT OR UPDATE OF fecha_fin ON membresias
FOR EACH ROW
EXECUTE FUNCTION generar_alertas_vencimiento();

------------------------
----- Optimizacion -----
------------------------

-- Para unir pagos y filtrar por fechas
CREATE INDEX idx_pagos_fecha ON pagos(fecha_pago);
CREATE INDEX idx_pagos_miembro ON pagos(id_miembro);

-- Para buscar membresías activas/inactivas
CREATE INDEX idx_membresias_miembro ON membresias(id_miembro);

-- Para accesos x fecha
CREATE INDEX idx_accesos_fecha ON accesos(fecha);

-- Membresias Activas
SELECT m.id,
       m.nombre,
       m.apellido_paterno,
       mb.fecha_inicio,
       mb.fecha_fin
FROM miembros m
JOIN membresias mb ON m.id = mb.id_miembro
WHERE mb.estado = 'Activo';

-- Membresias Vencidas
SELECT m.id, m.nombre, m.apellido_paterno, mb.estado, mb.fecha_fin
FROM miembros m
JOIN membresias mb ON m.id = mb.id_miembro
WHERE mb.estado <> 'Activo';

-- Ingresos x mes
SELECT date_trunc('month', fecha_pago) AS mes,
       SUM(monto) AS total_ingresos
FROM pagos
GROUP BY 1
ORDER BY mes;

-- Ingresos x tipo de membresia
SELECT tp.nombre AS tipo,
       SUM(p.monto) AS total
FROM pagos p
JOIN membresias mb ON p.id_membresia = mb.id
JOIN tipos_membresia tp ON mb.id_tipo = tp.id
GROUP BY tp.nombre
ORDER BY total DESC;


