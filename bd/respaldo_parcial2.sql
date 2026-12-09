-- Respaldo de la base de datos parcial2_bd2
-- Generado: 2026-12-08 22:37:57
-- Contiene: esquema completo (tablas y vistas) + datos. 'sesiones' y 'password_resets' no se respaldan.

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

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

-- Datos de usuarios (4 filas)
INSERT INTO usuarios (id, nombre_completo, usuario, correo, password_hash, rol, activo, creado_en) VALUES (1, 'Administrador del Sistema', 'admin', 'admin@example.com', 'pbkdf2:sha256:1000000$2KEEkQdPBBZ04UKc$6b2ece003853ed2af0fa34c62d00cba3a105b6a88aa59027d0720c2b0a6406e5', 'ADMIN', 1, '2026-12-09 03:37:56');
INSERT INTO usuarios (id, nombre_completo, usuario, correo, password_hash, rol, activo, creado_en) VALUES (2, 'Lic. Juan Pérez', 'jperez', 'jperez@example.com', 'pbkdf2:sha256:1000000$4ho3U6husyOEpllg$33558c7be545a090a80e5a42cb12603a13c7f225eee5c0d30ef354749d627e42', 'ABOGADO', 1, '2026-12-09 03:37:57');
INSERT INTO usuarios (id, nombre_completo, usuario, correo, password_hash, rol, activo, creado_en) VALUES (3, 'Lic. María González', 'mgonzalez', 'mgonzalez@example.com', 'pbkdf2:sha256:1000000$fIDjW8OS5DuWMopS$5c66585bdfbbc19326ba6a413013caa9f2bcbf39202dd46bd2ca4799a836246f', 'ABOGADO', 1, '2026-12-09 03:37:57');
INSERT INTO usuarios (id, nombre_completo, usuario, correo, password_hash, rol, activo, creado_en) VALUES (4, 'Lic. Carlos Ríos', 'crios', 'crios@example.com', 'pbkdf2:sha256:1000000$cMqCFDW1Mejm7owO$8f157220c6c44568967175523246856a56d2abd276100926c5d0693eab4fc2db', 'ABOGADO', 1, '2026-12-09 03:37:57');

-- Datos de licenciados (3 filas)
INSERT INTO licenciados (id, usuario_id, idoneidad, telefono, activo, creado_en) VALUES (1, 2, 'IDON-0001', '6000-0001', 1, '2026-12-09 03:37:57');
INSERT INTO licenciados (id, usuario_id, idoneidad, telefono, activo, creado_en) VALUES (2, 3, 'IDON-0002', '6000-0002', 1, '2026-12-09 03:37:57');
INSERT INTO licenciados (id, usuario_id, idoneidad, telefono, activo, creado_en) VALUES (3, 4, 'IDON-0003', '6000-0003', 1, '2026-12-09 03:37:57');

-- Datos de aseguradoras (5 filas)
INSERT INTO aseguradoras (id, nombre, ruc, activo) VALUES (1, 'ASSA', '0000-0001-0001', 1);
INSERT INTO aseguradoras (id, nombre, ruc, activo) VALUES (2, 'ANCON', '0000-0002-0002', 1);
INSERT INTO aseguradoras (id, nombre, ruc, activo) VALUES (3, 'CONANCE', '0000-0003-0003', 1);
INSERT INTO aseguradoras (id, nombre, ruc, activo) VALUES (4, 'PARTICULAR', 'N/A', 1);
INSERT INTO aseguradoras (id, nombre, ruc, activo) VALUES (5, 'INTEROCEANICA', '0000-0005-0005', 1);

-- Datos de tipos_caso (5 filas)
INSERT INTO tipos_caso (id, nombre, descripcion, activo) VALUES (1, 'ACCIDENTE DE TRANSITO', 'Reclamos por colisiones y daños vehiculares', 1);
INSERT INTO tipos_caso (id, nombre, descripcion, activo) VALUES (2, 'RECLAMO DE SEGURO', 'Disputas por cobertura o pago de pólizas', 1);
INSERT INTO tipos_caso (id, nombre, descripcion, activo) VALUES (3, 'DAÑOS Y PERJUICIOS', 'Indemnización por daños materiales o morales', 1);
INSERT INTO tipos_caso (id, nombre, descripcion, activo) VALUES (4, 'COBRO DE POLIZA', 'Cobro judicial de primas o indemnizaciones', 1);
INSERT INTO tipos_caso (id, nombre, descripcion, activo) VALUES (5, 'CIVIL', 'Procesos civiles generales', 1);

-- Datos de juzgados (6 filas)
INSERT INTO juzgados (id, nombre, ubicacion, activo) VALUES (1, 'JUZGADO 1RO', 'PEDREGAL', 1);
INSERT INTO juzgados (id, nombre, ubicacion, activo) VALUES (2, 'JUZGADO 3RO', 'PEDREGAL', 1);
INSERT INTO juzgados (id, nombre, ubicacion, activo) VALUES (3, 'JUZGADO 4TO', 'PEDREGAL', 1);
INSERT INTO juzgados (id, nombre, ubicacion, activo) VALUES (4, 'JUZGADO 5TO', 'PEDREGAL', 1);
INSERT INTO juzgados (id, nombre, ubicacion, activo) VALUES (5, 'ALCALDIA DE PANAMA', 'PANAMÁ', 1);
INSERT INTO juzgados (id, nombre, ubicacion, activo) VALUES (6, 'CHITRE', 'CHITRÉ', 1);

-- Datos de clientes (401 filas)
INSERT INTO clientes (id, nombre, cedula) VALUES (1, 'ANTHONY TREJOS', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (2, 'LUIS MOLINA', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (3, 'KATHERINE KENT', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (4, 'MARTIN ALVARADO', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (5, 'JOEL ARAUZ RODRIGUEZ', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (6, 'MICHELLE VEGA', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (7, 'CANDICE HENRY', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (8, 'CLIENTE DE PRUEBA REL0001', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (9, 'CLIENTE DE PRUEBA REL0002', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (10, 'CLIENTE DE PRUEBA REL0003', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (11, 'CLIENTE DE PRUEBA REL0004', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (12, 'CLIENTE DE PRUEBA REL0005', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (13, 'CLIENTE DE PRUEBA REL0006', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (14, 'CLIENTE DE PRUEBA REL0007', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (15, 'CLIENTE DE PRUEBA REL0008', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (16, 'CLIENTE DE PRUEBA REL0009', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (17, 'CLIENTE DE PRUEBA REL0010', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (18, 'CLIENTE DE PRUEBA REL0011', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (19, 'CLIENTE DE PRUEBA REL0012', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (20, 'CLIENTE DE PRUEBA REL0013', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (21, 'CLIENTE DE PRUEBA REL0014', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (22, 'CLIENTE DE PRUEBA REL0015', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (23, 'CLIENTE DE PRUEBA REL0016', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (24, 'CLIENTE DE PRUEBA REL0017', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (25, 'CLIENTE DE PRUEBA REL0018', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (26, 'CLIENTE DE PRUEBA REL0019', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (27, 'CLIENTE DE PRUEBA REL0020', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (28, 'CLIENTE DE PRUEBA REL0021', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (29, 'CLIENTE DE PRUEBA REL0022', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (30, 'CLIENTE DE PRUEBA REL0023', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (31, 'CLIENTE DE PRUEBA REL0024', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (32, 'CLIENTE DE PRUEBA REL0025', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (33, 'CLIENTE DE PRUEBA REL0026', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (34, 'CLIENTE DE PRUEBA REL0027', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (35, 'CLIENTE DE PRUEBA REL0028', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (36, 'CLIENTE DE PRUEBA REL0029', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (37, 'CLIENTE DE PRUEBA REL0030', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (38, 'CLIENTE DE PRUEBA REL0031', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (39, 'CLIENTE DE PRUEBA REL0032', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (40, 'CLIENTE DE PRUEBA REL0033', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (41, 'CLIENTE DE PRUEBA REL0034', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (42, 'CLIENTE DE PRUEBA REL0035', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (43, 'CLIENTE DE PRUEBA REL0036', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (44, 'CLIENTE DE PRUEBA REL0037', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (45, 'CLIENTE DE PRUEBA REL0038', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (46, 'CLIENTE DE PRUEBA REL0039', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (47, 'CLIENTE DE PRUEBA REL0040', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (48, 'CLIENTE DE PRUEBA REL0041', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (49, 'CLIENTE DE PRUEBA REL0042', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (50, 'CLIENTE DE PRUEBA REL0043', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (51, 'CLIENTE DE PRUEBA REL0044', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (52, 'CLIENTE DE PRUEBA REL0045', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (53, 'CLIENTE DE PRUEBA REL0046', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (54, 'CLIENTE DE PRUEBA REL0047', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (55, 'CLIENTE DE PRUEBA REL0048', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (56, 'CLIENTE DE PRUEBA REL0049', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (57, 'CLIENTE DE PRUEBA REL0050', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (58, 'CLIENTE DE PRUEBA REL0051', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (59, 'CLIENTE DE PRUEBA REL0052', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (60, 'CLIENTE DE PRUEBA REL0053', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (61, 'CLIENTE DE PRUEBA REL0054', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (62, 'CLIENTE DE PRUEBA REL0055', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (63, 'CLIENTE DE PRUEBA REL0056', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (64, 'CLIENTE DE PRUEBA REL0057', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (65, 'CLIENTE DE PRUEBA REL0058', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (66, 'CLIENTE DE PRUEBA REL0059', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (67, 'CLIENTE DE PRUEBA REL0060', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (68, 'CLIENTE DE PRUEBA REL0061', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (69, 'CLIENTE DE PRUEBA REL0062', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (70, 'CLIENTE DE PRUEBA REL0063', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (71, 'CLIENTE DE PRUEBA REL0064', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (72, 'CLIENTE DE PRUEBA REL0065', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (73, 'CLIENTE DE PRUEBA REL0066', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (74, 'CLIENTE DE PRUEBA REL0067', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (75, 'CLIENTE DE PRUEBA REL0068', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (76, 'CLIENTE DE PRUEBA REL0069', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (77, 'CLIENTE DE PRUEBA REL0070', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (78, 'CLIENTE DE PRUEBA REL0071', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (79, 'CLIENTE DE PRUEBA REL0072', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (80, 'CLIENTE DE PRUEBA REL0073', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (81, 'CLIENTE DE PRUEBA REL0074', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (82, 'CLIENTE DE PRUEBA REL0075', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (83, 'CLIENTE DE PRUEBA REL0076', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (84, 'CLIENTE DE PRUEBA REL0077', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (85, 'CLIENTE DE PRUEBA REL0078', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (86, 'CLIENTE DE PRUEBA REL0079', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (87, 'CLIENTE DE PRUEBA REL0080', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (88, 'CLIENTE DE PRUEBA REL0081', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (89, 'CLIENTE DE PRUEBA REL0082', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (90, 'CLIENTE DE PRUEBA REL0083', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (91, 'CLIENTE DE PRUEBA REL0084', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (92, 'CLIENTE DE PRUEBA REL0085', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (93, 'CLIENTE DE PRUEBA REL0086', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (94, 'CLIENTE DE PRUEBA REL0087', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (95, 'CLIENTE DE PRUEBA REL0088', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (96, 'CLIENTE DE PRUEBA REL0089', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (97, 'CLIENTE DE PRUEBA REL0090', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (98, 'CLIENTE DE PRUEBA REL0091', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (99, 'CLIENTE DE PRUEBA REL0092', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (100, 'CLIENTE DE PRUEBA REL0093', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (101, 'CLIENTE DE PRUEBA REL0094', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (102, 'CLIENTE DE PRUEBA REL0095', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (103, 'CLIENTE DE PRUEBA REL0096', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (104, 'CLIENTE DE PRUEBA REL0097', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (105, 'CLIENTE DE PRUEBA REL0098', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (106, 'CLIENTE DE PRUEBA REL0099', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (107, 'CLIENTE DE PRUEBA REL0100', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (108, 'CLIENTE DE PRUEBA REL0101', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (109, 'CLIENTE DE PRUEBA REL0102', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (110, 'CLIENTE DE PRUEBA REL0103', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (111, 'CLIENTE DE PRUEBA REL0104', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (112, 'CLIENTE DE PRUEBA REL0105', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (113, 'CLIENTE DE PRUEBA REL0106', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (114, 'CLIENTE DE PRUEBA REL0107', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (115, 'CLIENTE DE PRUEBA REL0108', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (116, 'CLIENTE DE PRUEBA REL0109', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (117, 'CLIENTE DE PRUEBA REL0110', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (118, 'CLIENTE DE PRUEBA REL0111', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (119, 'CLIENTE DE PRUEBA REL0112', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (120, 'CLIENTE DE PRUEBA REL0113', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (121, 'CLIENTE DE PRUEBA REL0114', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (122, 'CLIENTE DE PRUEBA REL0115', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (123, 'CLIENTE DE PRUEBA REL0116', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (124, 'CLIENTE DE PRUEBA REL0117', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (125, 'CLIENTE DE PRUEBA REL0118', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (126, 'CLIENTE DE PRUEBA REL0119', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (127, 'CLIENTE DE PRUEBA REL0120', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (128, 'CLIENTE DE PRUEBA REL0121', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (129, 'CLIENTE DE PRUEBA REL0122', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (130, 'CLIENTE DE PRUEBA REL0123', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (131, 'CLIENTE DE PRUEBA REL0124', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (132, 'CLIENTE DE PRUEBA REL0125', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (133, 'CLIENTE DE PRUEBA REL0126', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (134, 'CLIENTE DE PRUEBA REL0127', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (135, 'CLIENTE DE PRUEBA REL0128', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (136, 'CLIENTE DE PRUEBA REL0129', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (137, 'CLIENTE DE PRUEBA REL0130', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (138, 'CLIENTE DE PRUEBA REL0131', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (139, 'CLIENTE DE PRUEBA REL0132', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (140, 'CLIENTE DE PRUEBA REL0133', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (141, 'CLIENTE DE PRUEBA REL0134', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (142, 'CLIENTE DE PRUEBA REL0135', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (143, 'CLIENTE DE PRUEBA REL0136', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (144, 'CLIENTE DE PRUEBA REL0137', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (145, 'CLIENTE DE PRUEBA REL0138', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (146, 'CLIENTE DE PRUEBA REL0139', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (147, 'CLIENTE DE PRUEBA REL0140', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (148, 'CLIENTE DE PRUEBA REL0141', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (149, 'CLIENTE DE PRUEBA REL0142', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (150, 'CLIENTE DE PRUEBA REL0143', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (151, 'CLIENTE DE PRUEBA REL0144', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (152, 'CLIENTE DE PRUEBA REL0145', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (153, 'CLIENTE DE PRUEBA REL0146', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (154, 'CLIENTE DE PRUEBA REL0147', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (155, 'CLIENTE DE PRUEBA REL0148', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (156, 'CLIENTE DE PRUEBA REL0149', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (157, 'CLIENTE DE PRUEBA REL0150', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (158, 'CLIENTE DE PRUEBA REL0151', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (159, 'CLIENTE DE PRUEBA REL0152', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (160, 'CLIENTE DE PRUEBA REL0153', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (161, 'CLIENTE DE PRUEBA REL0154', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (162, 'CLIENTE DE PRUEBA REL0155', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (163, 'CLIENTE DE PRUEBA REL0156', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (164, 'CLIENTE DE PRUEBA REL0157', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (165, 'CLIENTE DE PRUEBA REL0158', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (166, 'CLIENTE DE PRUEBA REL0159', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (167, 'CLIENTE DE PRUEBA REL0160', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (168, 'CLIENTE DE PRUEBA REL0161', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (169, 'CLIENTE DE PRUEBA REL0162', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (170, 'CLIENTE DE PRUEBA REL0163', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (171, 'CLIENTE DE PRUEBA REL0164', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (172, 'CLIENTE DE PRUEBA REL0165', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (173, 'CLIENTE DE PRUEBA REL0166', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (174, 'CLIENTE DE PRUEBA REL0167', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (175, 'CLIENTE DE PRUEBA REL0168', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (176, 'CLIENTE DE PRUEBA REL0169', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (177, 'CLIENTE DE PRUEBA REL0170', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (178, 'CLIENTE DE PRUEBA REL0171', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (179, 'CLIENTE DE PRUEBA REL0172', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (180, 'CLIENTE DE PRUEBA REL0173', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (181, 'CLIENTE DE PRUEBA REL0174', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (182, 'CLIENTE DE PRUEBA REL0175', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (183, 'CLIENTE DE PRUEBA REL0176', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (184, 'CLIENTE DE PRUEBA REL0177', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (185, 'CLIENTE DE PRUEBA REL0178', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (186, 'CLIENTE DE PRUEBA REL0179', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (187, 'CLIENTE DE PRUEBA REL0180', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (188, 'CLIENTE DE PRUEBA REL0181', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (189, 'CLIENTE DE PRUEBA REL0182', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (190, 'CLIENTE DE PRUEBA REL0183', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (191, 'CLIENTE DE PRUEBA REL0184', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (192, 'CLIENTE DE PRUEBA REL0185', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (193, 'CLIENTE DE PRUEBA REL0186', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (194, 'CLIENTE DE PRUEBA REL0187', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (195, 'CLIENTE DE PRUEBA REL0188', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (196, 'CLIENTE DE PRUEBA REL0189', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (197, 'CLIENTE DE PRUEBA REL0190', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (198, 'CLIENTE DE PRUEBA REL0191', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (199, 'CLIENTE DE PRUEBA REL0192', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (200, 'CLIENTE DE PRUEBA REL0193', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (201, 'CLIENTE DE PRUEBA REL0194', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (202, 'CLIENTE DE PRUEBA REL0195', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (203, 'CLIENTE DE PRUEBA REL0196', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (204, 'CLIENTE DE PRUEBA REL0197', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (205, 'CLIENTE DE PRUEBA REL0198', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (206, 'CLIENTE DE PRUEBA REL0199', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (207, 'CLIENTE DE PRUEBA REL0200', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (208, 'CLIENTE DE PRUEBA REL0201', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (209, 'CLIENTE DE PRUEBA REL0202', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (210, 'CLIENTE DE PRUEBA REL0203', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (211, 'CLIENTE DE PRUEBA REL0204', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (212, 'CLIENTE DE PRUEBA REL0205', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (213, 'CLIENTE DE PRUEBA REL0206', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (214, 'CLIENTE DE PRUEBA REL0207', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (215, 'CLIENTE DE PRUEBA REL0208', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (216, 'CLIENTE DE PRUEBA REL0209', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (217, 'CLIENTE DE PRUEBA REL0210', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (218, 'CLIENTE DE PRUEBA REL0211', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (219, 'CLIENTE DE PRUEBA REL0212', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (220, 'CLIENTE DE PRUEBA REL0213', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (221, 'CLIENTE DE PRUEBA REL0214', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (222, 'CLIENTE DE PRUEBA REL0215', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (223, 'CLIENTE DE PRUEBA REL0216', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (224, 'CLIENTE DE PRUEBA REL0217', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (225, 'CLIENTE DE PRUEBA REL0218', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (226, 'CLIENTE DE PRUEBA REL0219', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (227, 'CLIENTE DE PRUEBA REL0220', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (228, 'CLIENTE DE PRUEBA REL0221', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (229, 'CLIENTE DE PRUEBA REL0222', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (230, 'CLIENTE DE PRUEBA REL0223', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (231, 'CLIENTE DE PRUEBA REL0224', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (232, 'CLIENTE DE PRUEBA REL0225', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (233, 'CLIENTE DE PRUEBA REL0226', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (234, 'CLIENTE DE PRUEBA REL0227', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (235, 'CLIENTE DE PRUEBA REL0228', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (236, 'CLIENTE DE PRUEBA REL0229', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (237, 'CLIENTE DE PRUEBA REL0230', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (238, 'CLIENTE DE PRUEBA REL0231', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (239, 'CLIENTE DE PRUEBA REL0232', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (240, 'CLIENTE DE PRUEBA REL0233', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (241, 'CLIENTE DE PRUEBA REL0234', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (242, 'CLIENTE DE PRUEBA REL0235', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (243, 'CLIENTE DE PRUEBA REL0236', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (244, 'CLIENTE DE PRUEBA REL0237', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (245, 'CLIENTE DE PRUEBA REL0238', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (246, 'CLIENTE DE PRUEBA REL0239', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (247, 'CLIENTE DE PRUEBA REL0240', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (248, 'CLIENTE DE PRUEBA REL0241', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (249, 'CLIENTE DE PRUEBA REL0242', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (250, 'CLIENTE DE PRUEBA REL0243', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (251, 'CLIENTE DE PRUEBA REL0244', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (252, 'CLIENTE DE PRUEBA REL0245', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (253, 'CLIENTE DE PRUEBA REL0246', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (254, 'CLIENTE DE PRUEBA REL0247', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (255, 'CLIENTE DE PRUEBA REL0248', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (256, 'CLIENTE DE PRUEBA REL0249', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (257, 'CLIENTE DE PRUEBA REL0250', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (258, 'CLIENTE DE PRUEBA REL0251', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (259, 'CLIENTE DE PRUEBA REL0252', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (260, 'CLIENTE DE PRUEBA REL0253', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (261, 'CLIENTE DE PRUEBA REL0254', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (262, 'CLIENTE DE PRUEBA REL0255', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (263, 'CLIENTE DE PRUEBA REL0256', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (264, 'CLIENTE DE PRUEBA REL0257', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (265, 'CLIENTE DE PRUEBA REL0258', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (266, 'CLIENTE DE PRUEBA REL0259', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (267, 'CLIENTE DE PRUEBA REL0260', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (268, 'CLIENTE DE PRUEBA REL0261', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (269, 'CLIENTE DE PRUEBA REL0262', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (270, 'CLIENTE DE PRUEBA REL0263', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (271, 'CLIENTE DE PRUEBA REL0264', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (272, 'CLIENTE DE PRUEBA REL0265', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (273, 'CLIENTE DE PRUEBA REL0266', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (274, 'CLIENTE DE PRUEBA REL0267', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (275, 'CLIENTE DE PRUEBA REL0268', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (276, 'CLIENTE DE PRUEBA REL0269', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (277, 'CLIENTE DE PRUEBA REL0270', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (278, 'CLIENTE DE PRUEBA REL0271', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (279, 'CLIENTE DE PRUEBA REL0272', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (280, 'CLIENTE DE PRUEBA REL0273', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (281, 'CLIENTE DE PRUEBA REL0274', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (282, 'CLIENTE DE PRUEBA REL0275', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (283, 'CLIENTE DE PRUEBA REL0276', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (284, 'CLIENTE DE PRUEBA REL0277', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (285, 'CLIENTE DE PRUEBA REL0278', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (286, 'CLIENTE DE PRUEBA REL0279', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (287, 'CLIENTE DE PRUEBA REL0280', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (288, 'CLIENTE DE PRUEBA REL0281', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (289, 'CLIENTE DE PRUEBA REL0282', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (290, 'CLIENTE DE PRUEBA REL0283', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (291, 'CLIENTE DE PRUEBA REL0284', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (292, 'CLIENTE DE PRUEBA REL0285', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (293, 'CLIENTE DE PRUEBA REL0286', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (294, 'CLIENTE DE PRUEBA REL0287', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (295, 'CLIENTE DE PRUEBA REL0288', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (296, 'CLIENTE DE PRUEBA REL0289', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (297, 'CLIENTE DE PRUEBA REL0290', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (298, 'CLIENTE DE PRUEBA REL0291', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (299, 'CLIENTE DE PRUEBA REL0292', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (300, 'CLIENTE DE PRUEBA REL0293', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (301, 'CLIENTE DE PRUEBA REL0294', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (302, 'CLIENTE DE PRUEBA REL0295', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (303, 'CLIENTE DE PRUEBA REL0296', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (304, 'CLIENTE DE PRUEBA REL0297', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (305, 'CLIENTE DE PRUEBA REL0298', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (306, 'CLIENTE DE PRUEBA REL0299', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (307, 'CLIENTE DE PRUEBA REL0300', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (308, 'CLIENTE DE PRUEBA REL0301', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (309, 'CLIENTE DE PRUEBA REL0302', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (310, 'CLIENTE DE PRUEBA REL0303', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (311, 'CLIENTE DE PRUEBA REL0304', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (312, 'CLIENTE DE PRUEBA REL0305', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (313, 'CLIENTE DE PRUEBA REL0306', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (314, 'CLIENTE DE PRUEBA REL0307', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (315, 'CLIENTE DE PRUEBA REL0308', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (316, 'CLIENTE DE PRUEBA REL0309', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (317, 'CLIENTE DE PRUEBA REL0310', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (318, 'CLIENTE DE PRUEBA REL0311', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (319, 'CLIENTE DE PRUEBA REL0312', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (320, 'CLIENTE DE PRUEBA REL0313', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (321, 'CLIENTE DE PRUEBA REL0314', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (322, 'CLIENTE DE PRUEBA REL0315', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (323, 'CLIENTE DE PRUEBA REL0316', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (324, 'CLIENTE DE PRUEBA REL0317', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (325, 'CLIENTE DE PRUEBA REL0318', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (326, 'CLIENTE DE PRUEBA REL0319', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (327, 'CLIENTE DE PRUEBA REL0320', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (328, 'CLIENTE DE PRUEBA REL0321', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (329, 'CLIENTE DE PRUEBA REL0322', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (330, 'CLIENTE DE PRUEBA REL0323', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (331, 'CLIENTE DE PRUEBA REL0324', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (332, 'CLIENTE DE PRUEBA REL0325', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (333, 'CLIENTE DE PRUEBA REL0326', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (334, 'CLIENTE DE PRUEBA REL0327', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (335, 'CLIENTE DE PRUEBA REL0328', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (336, 'CLIENTE DE PRUEBA REL0329', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (337, 'CLIENTE DE PRUEBA REL0330', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (338, 'CLIENTE DE PRUEBA REL0331', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (339, 'CLIENTE DE PRUEBA REL0332', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (340, 'CLIENTE DE PRUEBA REL0333', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (341, 'CLIENTE DE PRUEBA REL0334', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (342, 'CLIENTE DE PRUEBA REL0335', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (343, 'CLIENTE DE PRUEBA REL0336', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (344, 'CLIENTE DE PRUEBA REL0337', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (345, 'CLIENTE DE PRUEBA REL0338', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (346, 'CLIENTE DE PRUEBA REL0339', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (347, 'CLIENTE DE PRUEBA REL0340', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (348, 'CLIENTE DE PRUEBA REL0341', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (349, 'CLIENTE DE PRUEBA REL0342', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (350, 'CLIENTE DE PRUEBA REL0343', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (351, 'CLIENTE DE PRUEBA REL0344', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (352, 'CLIENTE DE PRUEBA REL0345', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (353, 'CLIENTE DE PRUEBA REL0346', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (354, 'CLIENTE DE PRUEBA REL0347', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (355, 'CLIENTE DE PRUEBA REL0348', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (356, 'CLIENTE DE PRUEBA REL0349', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (357, 'CLIENTE DE PRUEBA REL0350', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (358, 'CLIENTE DE PRUEBA REL0351', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (359, 'CLIENTE DE PRUEBA REL0352', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (360, 'CLIENTE DE PRUEBA REL0353', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (361, 'CLIENTE DE PRUEBA REL0354', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (362, 'CLIENTE DE PRUEBA REL0355', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (363, 'CLIENTE DE PRUEBA REL0356', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (364, 'CLIENTE DE PRUEBA REL0357', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (365, 'CLIENTE DE PRUEBA REL0358', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (366, 'CLIENTE DE PRUEBA REL0359', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (367, 'CLIENTE DE PRUEBA REL0360', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (368, 'CLIENTE DE PRUEBA REL0361', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (369, 'CLIENTE DE PRUEBA REL0362', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (370, 'CLIENTE DE PRUEBA REL0363', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (371, 'CLIENTE DE PRUEBA REL0364', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (372, 'CLIENTE DE PRUEBA REL0365', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (373, 'CLIENTE DE PRUEBA REL0366', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (374, 'CLIENTE DE PRUEBA REL0367', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (375, 'CLIENTE DE PRUEBA REL0368', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (376, 'CLIENTE DE PRUEBA REL0369', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (377, 'CLIENTE DE PRUEBA REL0370', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (378, 'CLIENTE DE PRUEBA REL0371', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (379, 'CLIENTE DE PRUEBA MGO0001', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (380, 'CLIENTE DE PRUEBA MGO0002', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (381, 'CLIENTE DE PRUEBA MGO0003', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (382, 'CLIENTE DE PRUEBA MGO0004', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (383, 'CLIENTE DE PRUEBA MGO0005', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (384, 'CLIENTE DE PRUEBA MGO0006', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (385, 'CLIENTE DE PRUEBA MGO0007', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (386, 'CLIENTE DE PRUEBA MGO0008', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (387, 'CLIENTE DE PRUEBA MGO0009', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (388, 'CLIENTE DE PRUEBA MGO0010', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (389, 'CLIENTE DE PRUEBA MGO0011', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (390, 'CLIENTE DE PRUEBA MGO0012', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (391, 'CLIENTE DE PRUEBA MGO0013', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (392, 'CLIENTE DE PRUEBA CRI0001', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (393, 'CLIENTE DE PRUEBA CRI0002', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (394, 'CLIENTE DE PRUEBA CRI0003', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (395, 'CLIENTE DE PRUEBA CRI0004', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (396, 'CLIENTE DE PRUEBA CRI0005', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (397, 'CLIENTE DE PRUEBA CRI0006', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (398, 'CLIENTE DE PRUEBA CRI0007', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (399, 'CLIENTE DE PRUEBA CRI0008', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (400, 'CLIENTE DE PRUEBA CRI0009', NULL);
INSERT INTO clientes (id, nombre, cedula) VALUES (401, 'CLIENTE DE PRUEBA CRI0010', NULL);

-- Datos de expedientes (401 filas)
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (1, 'EXP-DEMO-001', 1, 1, 4, 1, 1, 'EN_CURSO', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (2, 'EXP-DEMO-002', 2, 2, 3, 2, 1, 'PENDIENTE', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (3, 'EXP-DEMO-003', 1, 1, 4, 3, 1, 'EN_CURSO', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (4, 'EXP-DEMO-004', 3, 4, 1, 4, 1, 'PENDIENTE', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (5, 'EXP-DEMO-005', 4, 3, 2, 5, 1, 'EN_CURSO', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (6, 'EXP-DEMO-006', 5, 2, 5, 6, 1, 'PENDIENTE', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (7, 'EXP-DEMO-007', 2, 5, 6, 7, 1, 'EN_CURSO', 'Expediente de ejemplo del prototipo', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (8, 'EXP-REL-0001', 2, 4, 2, 8, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (9, 'EXP-REL-0002', 3, 5, 6, 9, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (10, 'EXP-REL-0003', 2, 4, 4, 10, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-11', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (11, 'EXP-REL-0004', 3, 3, 3, 11, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (12, 'EXP-REL-0005', 5, 1, 1, 12, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (13, 'EXP-REL-0006', 4, 4, 1, 13, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-29', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (14, 'EXP-REL-0007', 1, 1, 4, 14, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (15, 'EXP-REL-0008', 4, 3, 5, 15, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (16, 'EXP-REL-0009', 3, 2, 6, 16, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (17, 'EXP-REL-0010', 3, 5, 2, 17, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-24', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (18, 'EXP-REL-0011', 3, 2, 6, 18, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (19, 'EXP-REL-0012', 2, 3, 1, 19, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (20, 'EXP-REL-0013', 4, 4, 6, 20, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (21, 'EXP-REL-0014', 2, 4, 5, 21, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (22, 'EXP-REL-0015', 4, 3, 3, 22, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (23, 'EXP-REL-0016', 3, 4, 3, 23, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-11', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (24, 'EXP-REL-0017', 4, 3, 3, 24, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-19', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (25, 'EXP-REL-0018', 2, 4, 5, 25, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (26, 'EXP-REL-0019', 5, 5, 3, 26, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (27, 'EXP-REL-0020', 1, 1, 4, 27, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (28, 'EXP-REL-0021', 5, 2, 2, 28, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-24', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (29, 'EXP-REL-0022', 2, 1, 2, 29, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-09', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (30, 'EXP-REL-0023', 4, 4, 2, 30, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-10', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (31, 'EXP-REL-0024', 4, 1, 1, 31, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-09', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (32, 'EXP-REL-0025', 1, 3, 5, 32, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (33, 'EXP-REL-0026', 3, 2, 3, 33, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-30', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (34, 'EXP-REL-0027', 2, 4, 1, 34, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-09', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (35, 'EXP-REL-0028', 2, 1, 1, 35, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (36, 'EXP-REL-0029', 3, 1, 1, 36, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (37, 'EXP-REL-0030', 3, 2, 5, 37, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (38, 'EXP-REL-0031', 2, 1, 5, 38, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (39, 'EXP-REL-0032', 5, 5, 4, 39, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (40, 'EXP-REL-0033', 3, 2, 1, 40, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (41, 'EXP-REL-0034', 5, 2, 4, 41, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-22', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (42, 'EXP-REL-0035', 3, 4, 2, 42, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (43, 'EXP-REL-0036', 4, 1, 3, 43, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-29', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (44, 'EXP-REL-0037', 3, 1, 2, 44, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-14', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (45, 'EXP-REL-0038', 5, 1, 4, 45, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-11', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (46, 'EXP-REL-0039', 4, 4, 5, 46, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-03', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (47, 'EXP-REL-0040', 1, 5, 5, 47, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (48, 'EXP-REL-0041', 3, 3, 5, 48, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-27', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (49, 'EXP-REL-0042', 3, 4, 2, 49, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (50, 'EXP-REL-0043', 1, 1, 1, 50, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (51, 'EXP-REL-0044', 3, 3, 3, 51, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (52, 'EXP-REL-0045', 1, 5, 1, 52, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-19', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (53, 'EXP-REL-0046', 2, 5, 6, 53, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-01', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (54, 'EXP-REL-0047', 3, 4, 4, 54, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (55, 'EXP-REL-0048', 3, 1, 1, 55, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-12', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (56, 'EXP-REL-0049', 4, 4, 5, 56, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (57, 'EXP-REL-0050', 1, 2, 4, 57, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-11', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (58, 'EXP-REL-0051', 3, 5, 6, 58, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (59, 'EXP-REL-0052', 2, 4, 5, 59, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-11', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (60, 'EXP-REL-0053', 5, 3, 4, 60, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-18', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (61, 'EXP-REL-0054', 5, 5, 5, 61, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (62, 'EXP-REL-0055', 3, 2, 1, 62, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (63, 'EXP-REL-0056', 4, 3, 3, 63, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (64, 'EXP-REL-0057', 1, 2, 2, 64, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-27', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (65, 'EXP-REL-0058', 3, 5, 1, 65, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (66, 'EXP-REL-0059', 5, 5, 1, 66, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (67, 'EXP-REL-0060', 4, 4, 2, 67, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (68, 'EXP-REL-0061', 4, 2, 5, 68, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-11', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (69, 'EXP-REL-0062', 5, 2, 3, 69, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (70, 'EXP-REL-0063', 3, 5, 6, 70, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-12', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (71, 'EXP-REL-0064', 4, 1, 5, 71, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (72, 'EXP-REL-0065', 1, 2, 5, 72, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-16', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (73, 'EXP-REL-0066', 4, 4, 1, 73, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (74, 'EXP-REL-0067', 2, 5, 5, 74, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (75, 'EXP-REL-0068', 1, 3, 2, 75, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-09', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (76, 'EXP-REL-0069', 3, 1, 6, 76, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (77, 'EXP-REL-0070', 5, 2, 6, 77, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-25', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (78, 'EXP-REL-0071', 2, 3, 4, 78, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (79, 'EXP-REL-0072', 3, 4, 2, 79, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-22', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (80, 'EXP-REL-0073', 2, 3, 4, 80, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (81, 'EXP-REL-0074', 1, 1, 5, 81, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-03', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (82, 'EXP-REL-0075', 4, 1, 2, 82, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-02-27', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (83, 'EXP-REL-0076', 4, 4, 1, 83, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-01', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (84, 'EXP-REL-0077', 3, 4, 6, 84, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (85, 'EXP-REL-0078', 2, 4, 2, 85, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (86, 'EXP-REL-0079', 4, 1, 4, 86, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-03', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (87, 'EXP-REL-0080', 5, 1, 1, 87, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-02-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (88, 'EXP-REL-0081', 3, 5, 3, 88, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-27', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (89, 'EXP-REL-0082', 5, 4, 1, 89, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-29', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (90, 'EXP-REL-0083', 4, 5, 4, 90, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (91, 'EXP-REL-0084', 5, 2, 1, 91, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (92, 'EXP-REL-0085', 2, 2, 3, 92, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-30', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (93, 'EXP-REL-0086', 5, 4, 5, 93, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-10-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (94, 'EXP-REL-0087', 1, 4, 1, 94, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-02-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (95, 'EXP-REL-0088', 2, 1, 1, 95, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-13', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (96, 'EXP-REL-0089', 4, 2, 1, 96, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-13', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (97, 'EXP-REL-0090', 1, 3, 1, 97, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-05-22', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (98, 'EXP-REL-0091', 4, 2, 6, 98, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-30', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (99, 'EXP-REL-0092', 5, 1, 5, 99, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-08-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (100, 'EXP-REL-0093', 4, 2, 3, 100, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (101, 'EXP-REL-0094', 5, 2, 4, 101, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-10', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (102, 'EXP-REL-0095', 4, 2, 2, 102, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (103, 'EXP-REL-0096', 3, 4, 1, 103, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-02-14', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (104, 'EXP-REL-0097', 2, 1, 1, 104, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-19', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (105, 'EXP-REL-0098', 2, 1, 1, 105, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-04-18', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (106, 'EXP-REL-0099', 3, 4, 4, 106, 1, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (107, 'EXP-REL-0100', 1, 3, 3, 107, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (108, 'EXP-REL-0101', 4, 4, 3, 108, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-04-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (109, 'EXP-REL-0102', 1, 2, 5, 109, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-16', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (110, 'EXP-REL-0103', 1, 5, 3, 110, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (111, 'EXP-REL-0104', 1, 1, 6, 111, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-11-18', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (112, 'EXP-REL-0105', 2, 4, 6, 112, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (113, 'EXP-REL-0106', 5, 4, 3, 113, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (114, 'EXP-REL-0107', 3, 4, 4, 114, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-11-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (115, 'EXP-REL-0108', 5, 2, 3, 115, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-25', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (116, 'EXP-REL-0109', 2, 1, 4, 116, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-24', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (117, 'EXP-REL-0110', 5, 1, 5, 117, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (118, 'EXP-REL-0111', 2, 2, 6, 118, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (119, 'EXP-REL-0112', 2, 1, 6, 119, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (120, 'EXP-REL-0113', 4, 4, 6, 120, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-02-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (121, 'EXP-REL-0114', 4, 2, 2, 121, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (122, 'EXP-REL-0115', 5, 4, 1, 122, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-05', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (123, 'EXP-REL-0116', 4, 4, 4, 123, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-02-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (124, 'EXP-REL-0117', 5, 3, 3, 124, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-07-13', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (125, 'EXP-REL-0118', 4, 2, 3, 125, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-09-25', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (126, 'EXP-REL-0119', 1, 5, 4, 126, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (127, 'EXP-REL-0120', 4, 2, 3, 127, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-04-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (128, 'EXP-REL-0121', 4, 1, 3, 128, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-29', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (129, 'EXP-REL-0122', 5, 5, 3, 129, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-02-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (130, 'EXP-REL-0123', 3, 5, 5, 130, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (131, 'EXP-REL-0124', 2, 5, 5, 131, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-13', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (132, 'EXP-REL-0125', 2, 4, 6, 132, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-29', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (133, 'EXP-REL-0126', 4, 3, 3, 133, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-10', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (134, 'EXP-REL-0127', 2, 4, 3, 134, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (135, 'EXP-REL-0128', 5, 4, 1, 135, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-25', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (136, 'EXP-REL-0129', 3, 1, 5, 136, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-07-16', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (137, 'EXP-REL-0130', 1, 1, 5, 137, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (138, 'EXP-REL-0131', 3, 3, 2, 138, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (139, 'EXP-REL-0132', 1, 2, 3, 139, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-22', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (140, 'EXP-REL-0133', 4, 3, 1, 140, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (141, 'EXP-REL-0134', 5, 3, 6, 141, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-19', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (142, 'EXP-REL-0135', 5, 5, 3, 142, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-06-03', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (143, 'EXP-REL-0136', 4, 1, 5, 143, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-14', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (144, 'EXP-REL-0137', 4, 2, 3, 144, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-11-04', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (145, 'EXP-REL-0138', 4, 5, 1, 145, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-02-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (146, 'EXP-REL-0139', 4, 1, 5, 146, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-04', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (147, 'EXP-REL-0140', 4, 1, 3, 147, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-11-08', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (148, 'EXP-REL-0141', 2, 2, 4, 148, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (149, 'EXP-REL-0142', 2, 5, 4, 149, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-09-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (150, 'EXP-REL-0143', 2, 5, 4, 150, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-06-15', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (151, 'EXP-REL-0144', 2, 4, 6, 151, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-09-04', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (152, 'EXP-REL-0145', 1, 4, 2, 152, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-07-18', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (153, 'EXP-REL-0146', 3, 1, 1, 153, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-16', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (154, 'EXP-REL-0147', 5, 4, 5, 154, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-02-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (155, 'EXP-REL-0148', 5, 1, 2, 155, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-09-30', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (156, 'EXP-REL-0149', 3, 1, 5, 156, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-17', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (157, 'EXP-REL-0150', 2, 3, 1, 157, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-07-16', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (158, 'EXP-REL-0151', 1, 4, 4, 158, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-04', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (159, 'EXP-REL-0152', 5, 5, 4, 159, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (160, 'EXP-REL-0153', 5, 4, 1, 160, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-04-09', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (161, 'EXP-REL-0154', 5, 1, 2, 161, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-04-10', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (162, 'EXP-REL-0155', 4, 5, 4, 162, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (163, 'EXP-REL-0156', 1, 5, 2, 163, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (164, 'EXP-REL-0157', 3, 4, 3, 164, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-09-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (165, 'EXP-REL-0158', 1, 1, 1, 165, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-02', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (166, 'EXP-REL-0159', 2, 4, 4, 166, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-06-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (167, 'EXP-REL-0160', 4, 3, 1, 167, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-19', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (168, 'EXP-REL-0161', 1, 4, 4, 168, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (169, 'EXP-REL-0162', 1, 3, 4, 169, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-06-23', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (170, 'EXP-REL-0163', 5, 4, 6, 170, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-22', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (171, 'EXP-REL-0164', 3, 5, 1, 171, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-10', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (172, 'EXP-REL-0165', 2, 5, 3, 172, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-13', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (173, 'EXP-REL-0166', 5, 5, 1, 173, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-07-20', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (174, 'EXP-REL-0167', 2, 3, 4, 174, 1, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-03', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (175, 'EXP-REL-0168', 3, 4, 3, 175, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-16', '2019-02-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (176, 'EXP-REL-0169', 5, 1, 5, 176, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-22', '2019-02-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (177, 'EXP-REL-0170', 4, 2, 4, 177, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-04', '2019-02-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (178, 'EXP-REL-0171', 5, 3, 1, 178, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-02', '2019-03-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (179, 'EXP-REL-0172', 2, 1, 2, 179, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-23', '2018-08-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (180, 'EXP-REL-0173', 2, 2, 5, 180, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-16', '2018-11-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (181, 'EXP-REL-0174', 3, 4, 5, 181, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-19', '2018-10-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (182, 'EXP-REL-0175', 2, 3, 5, 182, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-31', '2019-05-22', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (183, 'EXP-REL-0176', 4, 5, 2, 183, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-06', '2018-10-24', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (184, 'EXP-REL-0177', 4, 1, 2, 184, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-23', '2018-10-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (185, 'EXP-REL-0178', 3, 5, 3, 185, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-09', '2018-07-24', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (186, 'EXP-REL-0179', 1, 1, 4, 186, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-17', '2018-05-07', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (187, 'EXP-REL-0180', 5, 2, 1, 187, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-28', '2019-02-18', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (188, 'EXP-REL-0181', 1, 3, 2, 188, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-04', '2019-06-03', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (189, 'EXP-REL-0182', 2, 3, 2, 189, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-30', '2019-05-18', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (190, 'EXP-REL-0183', 5, 3, 1, 190, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-17', '2019-06-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (191, 'EXP-REL-0184', 4, 1, 1, 191, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-01', '2018-04-04', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (192, 'EXP-REL-0185', 4, 5, 1, 192, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-26', '2018-11-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (193, 'EXP-REL-0186', 1, 1, 4, 193, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-26', '2019-03-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (194, 'EXP-REL-0187', 2, 2, 5, 194, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-22', '2018-12-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (195, 'EXP-REL-0188', 5, 3, 1, 195, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-30', '2019-01-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (196, 'EXP-REL-0189', 3, 5, 4, 196, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-13', '2018-08-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (197, 'EXP-REL-0190', 5, 5, 5, 197, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-23', '2018-05-03', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (198, 'EXP-REL-0191', 1, 4, 4, 198, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-09', '2018-04-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (199, 'EXP-REL-0192', 1, 4, 5, 199, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-21', '2019-04-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (200, 'EXP-REL-0193', 3, 5, 5, 200, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-17', '2018-12-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (201, 'EXP-REL-0194', 2, 4, 1, 201, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-19', '2018-11-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (202, 'EXP-REL-0195', 1, 1, 2, 202, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-09', '2019-04-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (203, 'EXP-REL-0196', 2, 4, 1, 203, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-28', '2018-05-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (204, 'EXP-REL-0197', 1, 4, 6, 204, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-24', '2019-02-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (205, 'EXP-REL-0198', 3, 1, 2, 205, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-12', '2019-01-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (206, 'EXP-REL-0199', 1, 2, 4, 206, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-07', '2019-03-27', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (207, 'EXP-REL-0200', 5, 3, 6, 207, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-19', '2019-04-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (208, 'EXP-REL-0201', 4, 4, 5, 208, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-15', '2018-10-11', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (209, 'EXP-REL-0202', 5, 1, 3, 209, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-10', '2019-04-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (210, 'EXP-REL-0203', 3, 3, 6, 210, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-13', '2019-05-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (211, 'EXP-REL-0204', 3, 5, 5, 211, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-10', '2018-05-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (212, 'EXP-REL-0205', 1, 2, 1, 212, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-31', '2019-01-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (213, 'EXP-REL-0206', 3, 1, 6, 213, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-20', '2018-10-27', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (214, 'EXP-REL-0207', 3, 1, 2, 214, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-05', '2018-12-11', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (215, 'EXP-REL-0208', 5, 4, 4, 215, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-01', '2018-12-14', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (216, 'EXP-REL-0209', 2, 2, 5, 216, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-06', '2019-03-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (217, 'EXP-REL-0210', 4, 2, 2, 217, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-03', '2018-12-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (218, 'EXP-REL-0211', 3, 1, 5, 218, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-11', '2019-02-17', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (219, 'EXP-REL-0212', 2, 4, 3, 219, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-23', '2019-08-18', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (220, 'EXP-REL-0213', 3, 1, 6, 220, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-04', '2018-08-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (221, 'EXP-REL-0214', 2, 4, 3, 221, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-24', '2019-07-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (222, 'EXP-REL-0215', 4, 2, 4, 222, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-12', '2019-06-08', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (223, 'EXP-REL-0216', 5, 5, 6, 223, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-04', '2019-01-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (224, 'EXP-REL-0217', 4, 3, 2, 224, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-09', '2018-10-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (225, 'EXP-REL-0218', 4, 1, 3, 225, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-24', '2019-03-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (226, 'EXP-REL-0219', 1, 5, 3, 226, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-18', '2019-02-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (227, 'EXP-REL-0220', 4, 4, 6, 227, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-20', '2019-01-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (228, 'EXP-REL-0221', 5, 1, 4, 228, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-11', '2019-02-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (229, 'EXP-REL-0222', 3, 5, 5, 229, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-20', '2019-07-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (230, 'EXP-REL-0223', 5, 5, 2, 230, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-17', '2019-07-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (231, 'EXP-REL-0224', 1, 3, 2, 231, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-15', '2019-03-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (232, 'EXP-REL-0225', 3, 4, 1, 232, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-04', '2018-10-17', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (233, 'EXP-REL-0226', 3, 2, 4, 233, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-08', '2018-12-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (234, 'EXP-REL-0227', 3, 4, 2, 234, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-11', '2018-11-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (235, 'EXP-REL-0228', 3, 1, 1, 235, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-16', '2019-04-07', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (236, 'EXP-REL-0229', 3, 5, 4, 236, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-17', '2018-12-17', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (237, 'EXP-REL-0230', 3, 1, 3, 237, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-06', '2018-10-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (238, 'EXP-REL-0231', 1, 5, 6, 238, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-07', '2018-09-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (239, 'EXP-REL-0232', 2, 5, 2, 239, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-18', '2019-01-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (240, 'EXP-REL-0233', 5, 5, 4, 240, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-25', '2018-08-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (241, 'EXP-REL-0234', 2, 1, 4, 241, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-26', '2018-09-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (242, 'EXP-REL-0235', 1, 3, 4, 242, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-21', '2018-10-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (243, 'EXP-REL-0236', 1, 1, 6, 243, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-23', '2018-11-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (244, 'EXP-REL-0237', 2, 1, 6, 244, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-30', '2018-05-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (245, 'EXP-REL-0238', 1, 1, 4, 245, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-27', '2018-04-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (246, 'EXP-REL-0239', 5, 5, 5, 246, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-28', '2018-07-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (247, 'EXP-REL-0240', 4, 3, 1, 247, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-30', '2018-12-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (248, 'EXP-REL-0241', 3, 3, 1, 248, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-23', '2018-08-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (249, 'EXP-REL-0242', 5, 3, 5, 249, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-19', '2018-07-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (250, 'EXP-REL-0243', 3, 5, 3, 250, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-09', '2018-05-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (251, 'EXP-REL-0244', 5, 2, 3, 251, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-08', '2018-09-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (252, 'EXP-REL-0245', 3, 1, 3, 252, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-23', '2018-04-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (253, 'EXP-REL-0246', 4, 1, 1, 253, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-08', '2018-11-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (254, 'EXP-REL-0247', 1, 1, 1, 254, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-16', '2019-04-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (255, 'EXP-REL-0248', 4, 5, 3, 255, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-13', '2018-12-10', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (256, 'EXP-REL-0249', 5, 2, 3, 256, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-20', '2018-07-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (257, 'EXP-REL-0250', 2, 2, 5, 257, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-12', '2018-06-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (258, 'EXP-REL-0251', 1, 1, 5, 258, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-24', '2018-07-27', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (259, 'EXP-REL-0252', 5, 5, 4, 259, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-13', '2018-03-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (260, 'EXP-REL-0253', 3, 2, 3, 260, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-15', '2019-01-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (261, 'EXP-REL-0254', 1, 4, 4, 261, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-07', '2018-11-27', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (262, 'EXP-REL-0255', 1, 3, 5, 262, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-01', '2018-12-04', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (263, 'EXP-REL-0256', 5, 5, 4, 263, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-20', '2019-02-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (264, 'EXP-REL-0257', 5, 1, 4, 264, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-28', '2019-03-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (265, 'EXP-REL-0258', 1, 2, 6, 265, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-02', '2018-11-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (266, 'EXP-REL-0259', 3, 3, 6, 266, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-13', '2018-11-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (267, 'EXP-REL-0260', 4, 1, 5, 267, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-23', '2018-11-07', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (268, 'EXP-REL-0261', 5, 1, 5, 268, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-08', '2019-04-24', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (269, 'EXP-REL-0262', 2, 1, 6, 269, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-27', '2018-07-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (270, 'EXP-REL-0263', 5, 1, 4, 270, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-01', '2018-10-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (271, 'EXP-REL-0264', 4, 5, 6, 271, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-11', '2018-09-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (272, 'EXP-REL-0265', 5, 2, 6, 272, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-06', '2018-11-04', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (273, 'EXP-REL-0266', 3, 2, 1, 273, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-28', '2018-04-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (274, 'EXP-REL-0267', 3, 5, 3, 274, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-12', '2018-08-03', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (275, 'EXP-REL-0268', 2, 3, 6, 275, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-03', '2018-12-11', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (276, 'EXP-REL-0269', 3, 4, 1, 276, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-06', '2019-02-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (277, 'EXP-REL-0270', 4, 4, 1, 277, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-27', '2019-04-14', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (278, 'EXP-REL-0271', 4, 2, 4, 278, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-27', '2018-10-22', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (279, 'EXP-REL-0272', 2, 5, 3, 279, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-27', '2018-07-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (280, 'EXP-REL-0273', 2, 4, 6, 280, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-04', '2018-07-04', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (281, 'EXP-REL-0274', 3, 2, 5, 281, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-22', '2018-09-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (282, 'EXP-REL-0275', 1, 3, 5, 282, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-24', '2018-08-08', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (283, 'EXP-REL-0276', 5, 4, 6, 283, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-03', '2019-01-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (284, 'EXP-REL-0277', 5, 2, 6, 284, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-11', '2018-10-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (285, 'EXP-REL-0278', 2, 3, 2, 285, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-24', '2018-09-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (286, 'EXP-REL-0279', 5, 2, 1, 286, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-14', '2019-02-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (287, 'EXP-REL-0280', 5, 5, 3, 287, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-11', '2019-08-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (288, 'EXP-REL-0281', 1, 4, 5, 288, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-03', '2018-06-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (289, 'EXP-REL-0282', 5, 5, 4, 289, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-05', '2018-04-11', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (290, 'EXP-REL-0283', 2, 4, 6, 290, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-08', '2019-01-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (291, 'EXP-REL-0284', 5, 5, 6, 291, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-01', '2019-04-07', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (292, 'EXP-REL-0285', 2, 4, 3, 292, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-26', '2019-01-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (293, 'EXP-REL-0286', 1, 3, 1, 293, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-04', '2018-06-03', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (294, 'EXP-REL-0287', 4, 3, 2, 294, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-26', '2018-12-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (295, 'EXP-REL-0288', 2, 4, 4, 295, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-12', '2018-03-10', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (296, 'EXP-REL-0289', 3, 2, 4, 296, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-10', '2018-08-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (297, 'EXP-REL-0290', 2, 3, 2, 297, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-15', '2019-01-19', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (298, 'EXP-REL-0291', 4, 3, 1, 298, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-23', '2018-11-24', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (299, 'EXP-REL-0292', 2, 2, 4, 299, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-11', '2019-04-08', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (300, 'EXP-REL-0293', 1, 2, 4, 300, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-24', '2019-03-17', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (301, 'EXP-REL-0294', 2, 3, 6, 301, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-14', '2019-09-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (302, 'EXP-REL-0295', 1, 3, 2, 302, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-02', '2018-10-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (303, 'EXP-REL-0296', 3, 1, 3, 303, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-16', '2018-08-18', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (304, 'EXP-REL-0297', 3, 1, 3, 304, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-15', '2019-04-17', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (305, 'EXP-REL-0298', 1, 2, 5, 305, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-09', '2018-05-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (306, 'EXP-REL-0299', 5, 5, 2, 306, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-30', '2018-07-09', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (307, 'EXP-REL-0300', 3, 5, 1, 307, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-12', '2019-04-22', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (308, 'EXP-REL-0301', 2, 2, 1, 308, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-18', '2019-04-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (309, 'EXP-REL-0302', 3, 3, 1, 309, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-15', '2019-04-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (310, 'EXP-REL-0303', 5, 3, 6, 310, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-10', '2018-01-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (311, 'EXP-REL-0304', 4, 4, 5, 311, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-19', '2018-08-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (312, 'EXP-REL-0305', 4, 4, 4, 312, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-05', '2018-09-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (313, 'EXP-REL-0306', 3, 4, 3, 313, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-07', '2019-02-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (314, 'EXP-REL-0307', 4, 4, 4, 314, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-16', '2018-11-07', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (315, 'EXP-REL-0308', 5, 1, 6, 315, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-13', '2019-07-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (316, 'EXP-REL-0309', 1, 4, 6, 316, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-29', '2018-10-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (317, 'EXP-REL-0310', 3, 3, 4, 317, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-18', '2019-03-04', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (318, 'EXP-REL-0311', 4, 3, 6, 318, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-29', '2018-10-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (319, 'EXP-REL-0312', 4, 1, 3, 319, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-27', '2019-08-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (320, 'EXP-REL-0313', 2, 1, 1, 320, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-05', '2019-03-10', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (321, 'EXP-REL-0314', 4, 4, 4, 321, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-25', '2018-11-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (322, 'EXP-REL-0315', 4, 3, 2, 322, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-15', '2019-02-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (323, 'EXP-REL-0316', 3, 1, 6, 323, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-18', '2019-02-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (324, 'EXP-REL-0317', 4, 2, 4, 324, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-15', '2018-10-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (325, 'EXP-REL-0318', 4, 3, 3, 325, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-25', '2019-01-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (326, 'EXP-REL-0319', 3, 4, 2, 326, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-27', '2018-06-04', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (327, 'EXP-REL-0320', 3, 1, 4, 327, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-18', '2018-05-07', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (328, 'EXP-REL-0321', 5, 3, 1, 328, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-10', '2018-05-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (329, 'EXP-REL-0322', 5, 5, 1, 329, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-20', '2018-12-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (330, 'EXP-REL-0323', 1, 2, 2, 330, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-08', '2019-05-26', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (331, 'EXP-REL-0324', 3, 3, 1, 331, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-29', '2019-01-12', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (332, 'EXP-REL-0325', 5, 5, 4, 332, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-08', '2019-03-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (333, 'EXP-REL-0326', 5, 5, 4, 333, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-10', '2019-02-14', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (334, 'EXP-REL-0327', 3, 3, 3, 334, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-03', '2018-04-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (335, 'EXP-REL-0328', 3, 1, 5, 335, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-25', '2018-10-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (336, 'EXP-REL-0329', 4, 3, 5, 336, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-05', '2018-12-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (337, 'EXP-REL-0330', 1, 2, 6, 337, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-27', '2018-12-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (338, 'EXP-REL-0331', 5, 1, 3, 338, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-20', '2018-08-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (339, 'EXP-REL-0332', 1, 5, 5, 339, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-11-14', '2019-07-14', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (340, 'EXP-REL-0333', 5, 5, 1, 340, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-27', '2018-09-24', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (341, 'EXP-REL-0334', 3, 5, 4, 341, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-17', '2019-06-27', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (342, 'EXP-REL-0335', 4, 1, 4, 342, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-30', '2018-04-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (343, 'EXP-REL-0336', 4, 4, 3, 343, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-16', '2018-11-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (344, 'EXP-REL-0337', 2, 5, 4, 344, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-08-01', '2019-02-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (345, 'EXP-REL-0338', 5, 3, 4, 345, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-23', '2018-10-18', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (346, 'EXP-REL-0339', 3, 3, 6, 346, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-27', '2018-05-10', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (347, 'EXP-REL-0340', 2, 4, 3, 347, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-25', '2018-04-26', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (348, 'EXP-REL-0341', 2, 4, 5, 348, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-18', '2018-04-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (349, 'EXP-REL-0342', 2, 1, 5, 349, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-19', '2019-01-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (350, 'EXP-REL-0343', 1, 3, 6, 350, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-03', '2019-04-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (351, 'EXP-REL-0344', 4, 2, 4, 351, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-07', '2018-06-10', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (352, 'EXP-REL-0345', 5, 4, 4, 352, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-22', '2018-09-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (353, 'EXP-REL-0346', 3, 4, 1, 353, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-03', '2018-12-31', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (354, 'EXP-REL-0347', 3, 4, 2, 354, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-14', '2018-06-28', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (355, 'EXP-REL-0348', 5, 3, 3, 355, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-18', '2018-11-03', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (356, 'EXP-REL-0349', 1, 4, 1, 356, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-22', '2018-10-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (357, 'EXP-REL-0350', 5, 1, 6, 357, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-03-24', '2018-07-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (358, 'EXP-REL-0351', 4, 1, 4, 358, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-14', '2018-10-30', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (359, 'EXP-REL-0352', 1, 4, 6, 359, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-26', '2018-06-21', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (360, 'EXP-REL-0353', 2, 3, 5, 360, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-13', '2019-02-10', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (361, 'EXP-REL-0354', 5, 1, 1, 361, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-25', '2018-12-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (362, 'EXP-REL-0355', 4, 3, 4, 362, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-12', '2018-06-17', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (363, 'EXP-REL-0356', 1, 5, 5, 363, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-03', '2018-09-13', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (364, 'EXP-REL-0357', 2, 4, 3, 364, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-15', '2018-09-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (365, 'EXP-REL-0358', 5, 3, 4, 365, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-25', '2019-05-22', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (366, 'EXP-REL-0359', 4, 4, 4, 366, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-03', '2018-10-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (367, 'EXP-REL-0360', 5, 3, 3, 367, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-06', '2019-01-15', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (368, 'EXP-REL-0361', 1, 5, 3, 368, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-18', '2018-06-20', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (369, 'EXP-REL-0362', 1, 1, 2, 369, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-09', '2018-05-01', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (370, 'EXP-REL-0363', 4, 1, 5, 370, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-09-20', '2019-05-06', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (371, 'EXP-REL-0364', 3, 3, 2, 371, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-04-19', '2018-08-25', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (372, 'EXP-REL-0365', 5, 3, 5, 372, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-01-17', '2018-04-23', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (373, 'EXP-REL-0366', 1, 4, 6, 373, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-13', '2018-03-29', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (374, 'EXP-REL-0367', 5, 2, 4, 374, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-05-01', '2018-09-21', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (375, 'EXP-REL-0368', 1, 2, 6, 375, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-07-11', '2019-04-14', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (376, 'EXP-REL-0369', 5, 1, 1, 376, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-06-27', '2019-03-24', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (377, 'EXP-REL-0370', 4, 2, 2, 377, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-02-01', '2018-09-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (378, 'EXP-REL-0371', 3, 5, 5, 378, 1, 'CERRADO', 'Dato de relleno ficticio', '2018-10-21', '2019-03-03', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (379, 'EXP-MGO-0001', 5, 2, 6, 379, 2, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-26', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (380, 'EXP-MGO-0002', 1, 1, 5, 380, 2, 'PENDIENTE', 'Dato de relleno ficticio', '2018-09-24', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (381, 'EXP-MGO-0003', 2, 1, 6, 381, 2, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (382, 'EXP-MGO-0004', 2, 2, 2, 382, 2, 'PENDIENTE', 'Dato de relleno ficticio', '2018-02-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (383, 'EXP-MGO-0005', 3, 5, 1, 383, 2, 'PENDIENTE', 'Dato de relleno ficticio', '2018-07-18', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (384, 'EXP-MGO-0006', 1, 2, 3, 384, 2, 'PENDIENTE', 'Dato de relleno ficticio', '2018-03-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (385, 'EXP-MGO-0007', 1, 1, 6, 385, 2, 'EN_CURSO', 'Dato de relleno ficticio', '2018-03-10', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (386, 'EXP-MGO-0008', 4, 2, 2, 386, 2, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-21', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (387, 'EXP-MGO-0009', 1, 4, 3, 387, 2, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (388, 'EXP-MGO-0010', 4, 5, 1, 388, 2, 'EN_CURSO', 'Dato de relleno ficticio', '2018-05-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (389, 'EXP-MGO-0011', 4, 4, 1, 389, 2, 'CERRADO', 'Dato de relleno ficticio', '2018-09-14', '2019-07-05', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (390, 'EXP-MGO-0012', 1, 4, 4, 390, 2, 'CERRADO', 'Dato de relleno ficticio', '2018-07-25', '2018-12-16', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (391, 'EXP-MGO-0013', 2, 4, 1, 391, 2, 'CERRADO', 'Dato de relleno ficticio', '2018-08-01', '2019-02-02', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (392, 'EXP-CRI-0001', 5, 5, 1, 392, 3, 'PENDIENTE', 'Dato de relleno ficticio', '2018-11-25', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (393, 'EXP-CRI-0002', 1, 5, 4, 393, 3, 'PENDIENTE', 'Dato de relleno ficticio', '2018-06-07', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (394, 'EXP-CRI-0003', 4, 5, 6, 394, 3, 'PENDIENTE', 'Dato de relleno ficticio', '2018-01-28', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (395, 'EXP-CRI-0004', 3, 3, 2, 395, 3, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-18', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (396, 'EXP-CRI-0005', 4, 4, 4, 396, 3, 'EN_CURSO', 'Dato de relleno ficticio', '2018-10-14', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (397, 'EXP-CRI-0006', 3, 3, 4, 397, 3, 'EN_CURSO', 'Dato de relleno ficticio', '2018-07-31', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (398, 'EXP-CRI-0007', 4, 5, 1, 398, 3, 'EN_CURSO', 'Dato de relleno ficticio', '2018-01-06', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (399, 'EXP-CRI-0008', 5, 1, 6, 399, 3, 'EN_CURSO', 'Dato de relleno ficticio', '2018-08-24', NULL, '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (400, 'EXP-CRI-0009', 5, 2, 2, 400, 3, 'CERRADO', 'Dato de relleno ficticio', '2018-10-28', '2019-07-22', '2026-12-09 03:37:57');
INSERT INTO expedientes (id, numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre, creado_en) VALUES (401, 'EXP-CRI-0010', 3, 4, 5, 401, 3, 'CERRADO', 'Dato de relleno ficticio', '2018-06-07', '2018-11-04', '2026-12-09 03:37:57');

-- Datos de audiencias (192 filas)
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (1, 1, '2019-01-07 08:00:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (2, 2, '2019-01-07 08:30:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (3, 3, '2019-01-07 09:00:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (4, 4, '2019-01-07 09:30:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (5, 5, '2019-01-07 10:00:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (6, 6, '2019-01-07 10:30:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (7, 7, '2019-01-07 11:00:00', 'Audiencia', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (8, 8, '2019-01-16 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (9, 9, '2019-01-19 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (10, 10, '2019-01-05 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (11, 11, '2019-01-18 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (12, 12, '2019-02-05 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (13, 13, '2019-01-12 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (14, 14, '2019-01-21 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (15, 15, '2019-01-26 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (16, 16, '2019-01-19 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (17, 17, '2019-01-22 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (18, 18, '2019-02-07 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (19, 19, '2019-01-09 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (20, 20, '2019-01-12 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (21, 21, '2019-02-16 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (22, 22, '2019-01-30 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (23, 23, '2019-02-23 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (24, 24, '2019-02-20 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (25, 25, '2019-01-24 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (26, 26, '2019-02-17 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (27, 27, '2019-02-20 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (28, 28, '2019-01-16 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (29, 29, '2019-02-14 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (30, 30, '2019-01-06 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (31, 31, '2019-01-17 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (32, 32, '2019-01-31 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (33, 33, '2019-02-27 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (34, 34, '2019-02-16 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (35, 35, '2019-02-08 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (36, 36, '2019-02-22 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (37, 37, '2019-02-09 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (38, 38, '2019-01-17 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (39, 39, '2019-02-10 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (40, 40, '2019-02-18 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (41, 41, '2019-02-18 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (42, 42, '2019-02-08 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (43, 43, '2019-02-24 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (44, 44, '2019-02-25 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (45, 45, '2019-02-28 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (46, 46, '2019-02-07 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (47, 47, '2019-01-22 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (48, 48, '2019-02-10 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (49, 49, '2019-02-22 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (50, 50, '2019-01-12 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (51, 51, '2019-01-08 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (52, 52, '2019-01-24 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (53, 53, '2019-01-01 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (54, 54, '2019-02-19 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (55, 55, '2019-02-04 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (56, 56, '2019-01-15 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (57, 57, '2019-01-26 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (58, 58, '2019-01-13 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (59, 59, '2019-01-06 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (60, 60, '2019-02-25 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (61, 61, '2019-01-06 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (62, 62, '2019-02-06 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (63, 63, '2019-02-25 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (64, 64, '2019-01-15 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (65, 65, '2019-01-02 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (66, 66, '2019-01-10 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (67, 67, '2019-01-20 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (68, 68, '2019-02-08 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (69, 69, '2019-02-27 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (70, 70, '2019-01-29 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (71, 71, '2019-02-24 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (72, 72, '2019-02-02 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (73, 73, '2019-01-04 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (74, 74, '2019-02-13 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (75, 75, '2019-01-28 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (76, 76, '2019-01-15 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (77, 77, '2019-01-20 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (78, 78, '2019-01-20 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (79, 79, '2019-02-27 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (80, 80, '2019-01-04 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (81, 81, '2019-02-24 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (82, 82, '2019-02-20 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (83, 83, '2019-01-11 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (84, 84, '2019-01-10 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (85, 85, '2019-01-18 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (86, 86, '2019-01-28 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (87, 87, '2019-01-09 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (88, 88, '2019-02-27 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (89, 89, '2019-01-17 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (90, 90, '2019-01-06 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (91, 91, '2019-02-05 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (92, 92, '2019-01-17 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (93, 93, '2019-01-14 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (94, 94, '2019-02-20 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (95, 95, '2019-01-19 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (96, 96, '2019-02-03 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (97, 97, '2019-02-28 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (98, 98, '2019-01-13 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (99, 99, '2019-02-28 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (100, 100, '2019-02-08 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (101, 101, '2019-01-05 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (102, 102, '2019-02-27 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (103, 103, '2019-02-08 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (104, 104, '2019-02-15 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (105, 105, '2019-01-09 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (106, 106, '2019-02-28 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (107, 107, '2019-02-19 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (108, 108, '2019-01-08 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (109, 109, '2019-02-14 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (110, 110, '2019-02-18 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (111, 111, '2019-01-26 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (112, 112, '2019-01-11 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (113, 113, '2019-01-10 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (114, 114, '2019-02-07 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (115, 115, '2019-01-25 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (116, 116, '2019-02-03 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (117, 117, '2019-02-22 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (118, 118, '2019-01-01 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (119, 119, '2019-02-16 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (120, 120, '2019-02-28 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (121, 121, '2019-02-18 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (122, 122, '2019-02-10 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (123, 123, '2019-01-18 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (124, 124, '2019-01-14 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (125, 125, '2019-01-14 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (126, 126, '2019-01-29 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (127, 127, '2019-01-24 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (128, 128, '2019-01-24 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (129, 129, '2019-02-16 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (130, 130, '2019-01-24 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (131, 131, '2019-01-01 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (132, 132, '2019-02-02 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (133, 133, '2019-01-09 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (134, 134, '2019-02-26 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (135, 135, '2019-01-20 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (136, 136, '2019-01-09 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (137, 137, '2019-01-31 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (138, 138, '2019-02-26 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (139, 139, '2019-01-14 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (140, 140, '2019-01-21 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (141, 141, '2019-02-25 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (142, 142, '2019-02-21 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (143, 143, '2019-02-01 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (144, 144, '2019-01-30 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (145, 145, '2019-01-21 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (146, 146, '2019-02-01 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (147, 147, '2019-02-08 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (148, 148, '2019-01-10 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (149, 149, '2019-01-04 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (150, 150, '2019-02-26 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (151, 151, '2019-01-16 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (152, 152, '2019-02-22 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (153, 153, '2019-01-18 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (154, 154, '2019-01-22 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (155, 155, '2019-02-18 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (156, 156, '2019-02-09 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (157, 157, '2019-02-11 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (158, 158, '2019-02-24 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (159, 159, '2019-01-25 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (160, 160, '2019-02-21 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (161, 161, '2019-02-05 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (162, 162, '2019-01-27 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (163, 163, '2019-02-24 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (164, 164, '2019-02-09 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (165, 165, '2019-01-22 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (166, 166, '2019-02-15 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (167, 167, '2019-01-11 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (168, 168, '2019-01-03 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (169, 169, '2019-01-31 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (170, 170, '2019-01-04 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (171, 171, '2019-01-27 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (172, 172, '2019-02-23 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (173, 173, '2019-01-04 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (174, 174, '2019-02-18 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (175, 379, '2019-02-11 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (176, 380, '2019-01-08 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (177, 381, '2019-01-08 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (178, 382, '2019-02-14 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (179, 383, '2019-01-11 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (180, 384, '2019-02-28 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (181, 385, '2019-02-03 12:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (182, 386, '2019-01-25 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (183, 387, '2019-02-24 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (184, 388, '2019-02-07 15:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (185, 392, '2019-01-21 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (186, 393, '2019-01-03 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (187, 394, '2019-01-08 10:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (188, 395, '2019-01-28 13:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (189, 396, '2019-01-09 14:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (190, 397, '2019-01-17 09:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (191, 398, '2019-01-04 08:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');
INSERT INTO audiencias (id, expediente_id, fecha_hora, descripcion, creado_en) VALUES (192, 399, '2019-02-28 11:00:00', 'Audiencia de relleno', '2026-12-09 03:37:57');

SET FOREIGN_KEY_CHECKS = 1;
