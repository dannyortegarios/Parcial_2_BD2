"""Genera un respaldo SQL (esquema + datos) de la base, usando solo PyMySQL.

Uso:  python -m bd.respaldo [archivo_salida]      (por defecto bd/respaldo_parcial2.sql)
Restaurar:  docker exec -i bd2t2 mariadb -u root -p < bd/respaldo_parcial2.sql

Alternativa estándar con la herramienta oficial:
  docker exec bd2t2 mariadb-dump -u root -p --databases parcial2_bd2 > bd/respaldo_mariadb-dump.sql
(no se respaldan 'sesiones' ni 'password_resets': son datos temporales)
"""
import os
import sys
from datetime import datetime

import pymysql

from config import cargar_config

AQUI = os.path.dirname(os.path.abspath(__file__))
# Orden de inserción respetando las llaves foráneas
TABLAS = ["usuarios", "licenciados", "aseguradoras", "tipos_caso", "juzgados", "clientes",
          "expedientes", "audiencias"]


def literal(v):
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "1" if v else "0"
    if isinstance(v, (int, float)):
        return str(v)
    if hasattr(v, "strftime"):
        v = v.strftime("%Y-%m-%d %H:%M:%S" if hasattr(v, "hour") else "%Y-%m-%d")
    s = str(v).replace("\\", "\\\\").replace("'", "''").replace("\n", "\\n").replace("\r", "\\r")
    return f"'{s}'"


def generar(conn, ruta, nombre_bd="parcial2_bd2"):
    with open(os.path.join(AQUI, "schema.sql"), encoding="utf-8") as f:
        esquema = f.read().replace("parcial2_bd2", nombre_bd)
    lineas = [
        "-- Respaldo de la base de datos " + nombre_bd,
        f"-- Generado: {datetime.now():%Y-%m-%d %H:%M:%S}",
        "-- Contiene: esquema completo (tablas y vistas) + datos. 'sesiones' y 'password_resets' no se respaldan.",
        "", "SET NAMES utf8mb4;", "SET FOREIGN_KEY_CHECKS = 0;", "", esquema.strip(), "",
    ]
    with conn.cursor() as cur:
        for tabla in TABLAS:
            cur.execute(f"SELECT * FROM {tabla} ORDER BY id")
            filas = cur.fetchall()
            lineas.append(f"-- Datos de {tabla} ({len(filas)} filas)")
            for f in filas:
                cols = ", ".join(f.keys())
                vals = ", ".join(literal(v) for v in f.values())
                lineas.append(f"INSERT INTO {tabla} ({cols}) VALUES ({vals});")
            lineas.append("")
    lineas.append("SET FOREIGN_KEY_CHECKS = 1;")
    with open(ruta, "w", encoding="utf-8") as f:
        f.write("\n".join(lineas) + "\n")


def main():
    cfg = cargar_config()
    ruta = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, "respaldo_parcial2.sql")
    conn = pymysql.connect(host=cfg["DB_HOST"], port=cfg["DB_PORT"], user=cfg["DB_USER"],
                           password=cfg["DB_PASSWORD"], database=cfg["DB_NAME"], charset="utf8mb4",
                           cursorclass=pymysql.cursors.DictCursor)
    try:
        generar(conn, ruta, cfg["DB_NAME"])
    finally:
        conn.close()
    print(f"Respaldo escrito en {ruta}")


if __name__ == "__main__":
    main()
