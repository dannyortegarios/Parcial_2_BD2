"""Crea la base de datos y las tablas ejecutando schema.sql con PyMySQL.

Uso:  python -m bd.crear_bd            (usa DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME)
"""
import os
import sys

import pymysql

from config import cargar_config

RUTA_SCHEMA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "schema.sql")


def sentencias(texto):
    """Separa el script en sentencias (sin procedimientos, así que basta ';' al final de línea)."""
    limpio = []
    for linea in texto.splitlines():
        if linea.strip().startswith("--"):
            continue
        limpio.append(linea)
    for parte in "\n".join(limpio).split(";"):
        parte = parte.strip()
        if parte:
            yield parte


def aplicar_schema(cfg, nombre_bd=None):
    """Ejecuta schema.sql. Si nombre_bd se indica, reemplaza 'parcial2_bd2' por ese nombre."""
    with open(RUTA_SCHEMA, encoding="utf-8") as f:
        texto = f.read()
    if nombre_bd and nombre_bd != "parcial2_bd2":
        texto = texto.replace("parcial2_bd2", nombre_bd)
    conn = pymysql.connect(
        host=cfg["DB_HOST"], port=cfg["DB_PORT"], user=cfg["DB_USER"],
        password=cfg["DB_PASSWORD"], charset="utf8mb4", autocommit=True,
    )
    try:
        with conn.cursor() as cur:
            for s in sentencias(texto):
                cur.execute(s)
    finally:
        conn.close()


def main():
    cfg = cargar_config()
    try:
        aplicar_schema(cfg, cfg["DB_NAME"])
    except pymysql.err.OperationalError as e:
        print(f"No pude conectarme a MariaDB en {cfg['DB_HOST']}:{cfg['DB_PORT']} "
              f"como {cfg['DB_USER']}: {e}", file=sys.stderr)
        print("Revisa 'docker ps' (puerto publicado) y la variable DB_PASSWORD.", file=sys.stderr)
        sys.exit(1)
    print(f"Esquema aplicado en la base '{cfg['DB_NAME']}'.")


if __name__ == "__main__":
    main()
