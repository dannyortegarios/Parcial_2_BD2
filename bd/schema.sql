-- ============================================================
-- Parcial 2 - Base de Datos II
-- Sistema de gestión de expedientes legales (MariaDB 10.5+)
-- Módulos: Login, Expedientes, Aseguradoras, Tipos de caso, Licenciados
-- Ejecución:  python -m bd.crear_bd     (o: mariadb -u root -p < bd/schema.sql)
-- Es idempotente: usa IF NOT EXISTS / CREATE OR REPLACE y NO borra datos.
-- ============================================================

CREATE DATABASE IF NOT EXISTS parcial2_bd2
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE parcial2_bd2;

-- ---------- usuarios (módulo Login) ----------
CREATE TABLE IF NOT EXISTS usuarios (
  id              INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre_completo VARCHAR(120) NOT NULL,
  usuario         VARCHAR(50)  NOT NULL,
  correo          VARCHAR(120) NOT NULL,
  password_hash   VARCHAR(255) NOT NULL,            -- nunca texto plano
  rol             ENUM('ADMIN','ABOGADO') NOT NULL DEFAULT 'ABOGADO',
  activo          TINYINT(1)   NOT NULL DEFAULT 1,  -- baja lógica
  creado_en       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_usuarios_usuario (usuario),
  UNIQUE KEY uq_usuarios_correo (correo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- sesiones: token de sesión con expiración (se guarda su SHA-256) ----------
CREATE TABLE IF NOT EXISTS sesiones (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  usuario_id  INT UNSIGNED NOT NULL,
  token_hash  CHAR(64)     NOT NULL,
  creado_en   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expira_en   DATETIME     NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_sesiones_token (token_hash),
  KEY idx_sesiones_expira (expira_en),
  CONSTRAINT fk_sesiones_usuario FOREIGN KEY (usuario_id)
    REFERENCES usuarios (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- password_resets (token guardado como SHA-256) ----------
CREATE TABLE IF NOT EXISTS password_resets (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  usuario_id  INT UNSIGNED NOT NULL,
  token       CHAR(64)     NOT NULL,
  expira_en   DATETIME     NOT NULL,
  usado       TINYINT(1)   NOT NULL DEFAULT 0,
  creado_en   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_password_resets_token (token),
  CONSTRAINT fk_resets_usuario FOREIGN KEY (usuario_id)
    REFERENCES usuarios (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- licenciados (módulo Licenciado/Abogado) ----------
-- Datos profesionales del abogado. El nombre y el correo viven solo en usuarios (3FN):
-- licenciados se relaciona 1 a 1 con usuarios.
CREATE TABLE IF NOT EXISTS licenciados (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  usuario_id  INT UNSIGNED NOT NULL,
  idoneidad   VARCHAR(30)  NOT NULL,       -- N.º de idoneidad profesional
  telefono    VARCHAR(20)  NULL,
  activo      TINYINT(1)   NOT NULL DEFAULT 1,
  creado_en   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_licenciados_usuario (usuario_id),
  UNIQUE KEY uq_licenciados_idoneidad (idoneidad),
  CONSTRAINT fk_lic_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- aseguradoras (módulo Aseguradoras) ----------
CREATE TABLE IF NOT EXISTS aseguradoras (
  id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre  VARCHAR(100) NOT NULL,
  ruc     VARCHAR(30)  NOT NULL,        -- 'N/A' para PARTICULAR
  activo  TINYINT(1)   NOT NULL DEFAULT 1,
  PRIMARY KEY (id),
  UNIQUE KEY uq_aseguradoras_nombre (nombre),
  UNIQUE KEY uq_aseguradoras_ruc (ruc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- tipos_caso (módulo Tipo de Casos) ----------
CREATE TABLE IF NOT EXISTS tipos_caso (
  id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre       VARCHAR(80)  NOT NULL,
  descripcion  VARCHAR(255) NULL,
  activo       TINYINT(1)   NOT NULL DEFAULT 1,
  PRIMARY KEY (id),
  UNIQUE KEY uq_tipos_caso_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- juzgados ----------
CREATE TABLE IF NOT EXISTS juzgados (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre     VARCHAR(100) NOT NULL,
  ubicacion  VARCHAR(100) NOT NULL,
  activo     TINYINT(1)   NOT NULL DEFAULT 1,
  PRIMARY KEY (id),
  UNIQUE KEY uq_juzgados_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- clientes ----------
CREATE TABLE IF NOT EXISTS clientes (
  id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre  VARCHAR(150) NOT NULL,
  cedula  VARCHAR(20)  NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_clientes_cedula (cedula),
  KEY idx_clientes_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- expedientes (módulo Expedientes) ----------
CREATE TABLE IF NOT EXISTS expedientes (
  id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
  numero         VARCHAR(30)  NOT NULL,
  aseguradora_id INT UNSIGNED NOT NULL,
  tipo_caso_id   INT UNSIGNED NOT NULL,
  juzgado_id     INT UNSIGNED NOT NULL,
  cliente_id     INT UNSIGNED NOT NULL,
  licenciado_id  INT UNSIGNED NOT NULL,
  estado         ENUM('PENDIENTE','EN_CURSO','CERRADO') NOT NULL DEFAULT 'PENDIENTE',
  descripcion    TEXT NULL,
  fecha_apertura DATE NOT NULL,
  fecha_cierre   DATE NULL,
  creado_en      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_expedientes_numero (numero),
  KEY idx_expedientes_estado (estado),
  KEY idx_expedientes_licenciado (licenciado_id),
  KEY idx_expedientes_tipo_caso (tipo_caso_id),
  CONSTRAINT fk_exp_aseguradora FOREIGN KEY (aseguradora_id) REFERENCES aseguradoras (id),
  CONSTRAINT fk_exp_tipo_caso   FOREIGN KEY (tipo_caso_id)   REFERENCES tipos_caso (id),
  CONSTRAINT fk_exp_juzgado     FOREIGN KEY (juzgado_id)     REFERENCES juzgados (id),
  CONSTRAINT fk_exp_cliente     FOREIGN KEY (cliente_id)     REFERENCES clientes (id),
  CONSTRAINT fk_exp_licenciado  FOREIGN KEY (licenciado_id)  REFERENCES licenciados (id),
  CONSTRAINT ck_exp_fechas CHECK (fecha_cierre IS NULL OR fecha_cierre >= fecha_apertura)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- audiencias (agenda del día) ----------
CREATE TABLE IF NOT EXISTS audiencias (
  id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
  expediente_id INT UNSIGNED NOT NULL,
  fecha_hora    DATETIME     NOT NULL,
  descripcion   VARCHAR(255) NULL,
  creado_en     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_audiencias_fecha (fecha_hora),
  KEY idx_audiencias_expediente (expediente_id),
  CONSTRAINT fk_aud_expediente FOREIGN KEY (expediente_id)
    REFERENCES expedientes (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- VISTAS
-- ============================================================

-- Vista 1: agenda (audiencias con todos los datos para mostrarlas)
CREATE OR REPLACE VIEW v_agenda_dia AS
SELECT a.id AS audiencia_id, a.fecha_hora, e.id AS expediente_id, e.numero, e.estado,
       e.licenciado_id, s.nombre AS aseguradora, c.nombre AS cliente,
       j.nombre AS juzgado, j.ubicacion AS ubicacion
FROM audiencias a
JOIN expedientes  e ON e.id = a.expediente_id
JOIN aseguradoras s ON s.id = e.aseguradora_id
JOIN clientes     c ON c.id = e.cliente_id
JOIN juzgados     j ON j.id = e.juzgado_id;

-- Vista 2: expedientes con sus nombres (consulta del módulo Expedientes)
CREATE OR REPLACE VIEW v_expedientes_detalle AS
SELECT e.id, e.numero, e.estado, e.descripcion, e.fecha_apertura, e.fecha_cierre,
       e.aseguradora_id, s.nombre AS aseguradora,
       e.tipo_caso_id,   t.nombre AS tipo_caso,
       e.juzgado_id,     j.nombre AS juzgado, j.ubicacion AS ubicacion,
       e.cliente_id,     c.nombre AS cliente, c.cedula AS cliente_cedula,
       e.licenciado_id,  u.nombre_completo AS licenciado
FROM expedientes e
JOIN aseguradoras s ON s.id = e.aseguradora_id
JOIN tipos_caso   t ON t.id = e.tipo_caso_id
JOIN juzgados     j ON j.id = e.juzgado_id
JOIN clientes     c ON c.id = e.cliente_id
JOIN licenciados  l ON l.id = e.licenciado_id
JOIN usuarios     u ON u.id = l.usuario_id;

-- Vista 3: carga de trabajo por licenciado
CREATE OR REPLACE VIEW v_resumen_licenciado AS
SELECT l.id AS licenciado_id, u.nombre_completo AS licenciado, l.idoneidad,
       COUNT(e.id) AS total,
       COALESCE(SUM(CASE WHEN e.estado = 'PENDIENTE' THEN 1 ELSE 0 END), 0) AS pendientes,
       COALESCE(SUM(CASE WHEN e.estado = 'EN_CURSO'  THEN 1 ELSE 0 END), 0) AS en_curso,
       COALESCE(SUM(CASE WHEN e.estado = 'CERRADO'   THEN 1 ELSE 0 END), 0) AS cerrados
FROM licenciados l
JOIN usuarios u ON u.id = l.usuario_id
LEFT JOIN expedientes e ON e.licenciado_id = l.id
GROUP BY l.id, u.nombre_completo, l.idoneidad;

-- Vista 4: expedientes por tipo de caso
CREATE OR REPLACE VIEW v_resumen_tipo_caso AS
SELECT t.id AS tipo_caso_id, t.nombre AS tipo_caso,
       COUNT(e.id) AS total,
       COALESCE(SUM(CASE WHEN e.estado = 'PENDIENTE' THEN 1 ELSE 0 END), 0) AS pendientes,
       COALESCE(SUM(CASE WHEN e.estado = 'EN_CURSO'  THEN 1 ELSE 0 END), 0) AS en_curso,
       COALESCE(SUM(CASE WHEN e.estado = 'CERRADO'   THEN 1 ELSE 0 END), 0) AS cerrados
FROM tipos_caso t
LEFT JOIN expedientes e ON e.tipo_caso_id = t.id
GROUP BY t.id, t.nombre;

-- Vista 5: expedientes por aseguradora
CREATE OR REPLACE VIEW v_resumen_aseguradora AS
SELECT s.id AS aseguradora_id, s.nombre AS aseguradora, s.ruc,
       COUNT(e.id) AS total,
       COALESCE(SUM(CASE WHEN e.estado = 'PENDIENTE' THEN 1 ELSE 0 END), 0) AS pendientes,
       COALESCE(SUM(CASE WHEN e.estado = 'EN_CURSO'  THEN 1 ELSE 0 END), 0) AS en_curso,
       COALESCE(SUM(CASE WHEN e.estado = 'CERRADO'   THEN 1 ELSE 0 END), 0) AS cerrados
FROM aseguradoras s
LEFT JOIN expedientes e ON e.aseguradora_id = s.id
GROUP BY s.id, s.nombre, s.ruc;
