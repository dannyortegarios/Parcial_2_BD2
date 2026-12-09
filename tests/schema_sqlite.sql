-- Equivalente SQLite de las TABLAS de bd/schema.sql, SOLO para las pruebas sin MariaDB.
-- Las vistas se toman tal cual de bd/schema.sql (conftest.py).
CREATE TABLE usuarios (
  id INTEGER PRIMARY KEY AUTOINCREMENT, nombre_completo TEXT NOT NULL, usuario TEXT NOT NULL UNIQUE COLLATE NOCASE,
  correo TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, rol TEXT NOT NULL DEFAULT 'ABOGADO',
  activo INTEGER NOT NULL DEFAULT 1, creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE sesiones (
  id INTEGER PRIMARY KEY AUTOINCREMENT, usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE, creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, expira_en TEXT NOT NULL);
CREATE TABLE password_resets (
  id INTEGER PRIMARY KEY AUTOINCREMENT, usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  token TEXT NOT NULL UNIQUE, expira_en TEXT NOT NULL, usado INTEGER NOT NULL DEFAULT 0,
  creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE licenciados (
  id INTEGER PRIMARY KEY AUTOINCREMENT, usuario_id INTEGER NOT NULL UNIQUE REFERENCES usuarios(id),
  idoneidad TEXT NOT NULL UNIQUE, telefono TEXT, activo INTEGER NOT NULL DEFAULT 1, creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE tipos_caso (
  id INTEGER PRIMARY KEY AUTOINCREMENT, nombre TEXT NOT NULL UNIQUE, descripcion TEXT, activo INTEGER NOT NULL DEFAULT 1);
CREATE TABLE aseguradoras (
  id INTEGER PRIMARY KEY AUTOINCREMENT, nombre TEXT NOT NULL UNIQUE, ruc TEXT NOT NULL UNIQUE, activo INTEGER NOT NULL DEFAULT 1);
CREATE TABLE juzgados (
  id INTEGER PRIMARY KEY AUTOINCREMENT, nombre TEXT NOT NULL UNIQUE, ubicacion TEXT NOT NULL, activo INTEGER NOT NULL DEFAULT 1);
CREATE TABLE clientes (
  id INTEGER PRIMARY KEY AUTOINCREMENT, nombre TEXT NOT NULL, cedula TEXT UNIQUE);
CREATE TABLE expedientes (
  id INTEGER PRIMARY KEY AUTOINCREMENT, numero TEXT NOT NULL UNIQUE,
  aseguradora_id INTEGER NOT NULL REFERENCES aseguradoras(id), tipo_caso_id INTEGER NOT NULL REFERENCES tipos_caso(id), juzgado_id INTEGER NOT NULL REFERENCES juzgados(id),
  cliente_id INTEGER NOT NULL REFERENCES clientes(id), licenciado_id INTEGER NOT NULL REFERENCES licenciados(id),
  estado TEXT NOT NULL DEFAULT 'PENDIENTE' CHECK (estado IN ('PENDIENTE','EN_CURSO','CERRADO')),
  descripcion TEXT, fecha_apertura TEXT NOT NULL, fecha_cierre TEXT, creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (fecha_cierre IS NULL OR fecha_cierre >= fecha_apertura));
CREATE INDEX idx_expedientes_estado ON expedientes(estado);
CREATE INDEX idx_expedientes_licenciado ON expedientes(licenciado_id);
CREATE TABLE audiencias (
  id INTEGER PRIMARY KEY AUTOINCREMENT, expediente_id INTEGER NOT NULL REFERENCES expedientes(id) ON DELETE CASCADE,
  fecha_hora TEXT NOT NULL, descripcion TEXT, creado_en TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
CREATE INDEX idx_audiencias_fecha ON audiencias(fecha_hora);
