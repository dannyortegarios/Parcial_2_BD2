"""Funciones de consulta (siempre parametrizadas) sobre la conexión de connections.py."""
from connections import get_db


def consultar(sql, params=()):
    """SELECT -> lista de dicts."""
    with get_db().cursor() as cur:
        cur.execute(sql, params)
        return list(cur.fetchall())


def consultar_uno(sql, params=()):
    filas = consultar(sql, params)
    return filas[0] if filas else None


def ejecutar(sql, params=()):
    """INSERT/UPDATE/DELETE. No hace commit: lo hace la ruta (transacción)."""
    with get_db().cursor() as cur:
        cur.execute(sql, params)
        return cur.lastrowid
