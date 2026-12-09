#!/usr/bin/env bash
# Arranque único: prepara el entorno, crea la base, carga los datos e inicia el servidor.
#   ./iniciar.sh                      (te pide la contraseña de root de MariaDB)
#   DB_PASSWORD=miclave ./iniciar.sh  (sin preguntar)
set -euo pipefail
cd "$(dirname "$0")"

export DB_HOST="${DB_HOST:-127.0.0.1}"
export DB_PORT="${DB_PORT:-3308}"      # puerto publicado de tu contenedor bd2t2
export DB_USER="${DB_USER:-root}"
export DB_NAME="${DB_NAME:-parcial2_bd2}"

if [ -z "${DB_PASSWORD+x}" ]; then
  read -r -s -p "Contraseña de ${DB_USER} en MariaDB (${DB_HOST}:${DB_PORT}) [Enter si no tiene]: " DB_PASSWORD
  echo
fi
export DB_PASSWORD

# Entorno virtual: usa el activo, o ./.venv, o lo crea.
if [ -z "${VIRTUAL_ENV:-}" ]; then
  [ -d .venv ] || python3 -m venv .venv
  # shellcheck disable=SC1091
  source .venv/bin/activate
fi

echo ">> Instalando dependencias (Flask, PyMySQL, pytest)..."
python -m pip install -q -r requirements.txt

echo ">> Creando base y tablas..."
python -m bd.crear_bd

echo ">> Cargando datos de ejemplo..."
python -m bd.datos

echo ">> Servidor en http://127.0.0.1:${PORT:-5000}   (admin / Admin2019!  ·  jperez / Taller2019!)"
exec python main.py
