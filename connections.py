"""Conexión a MariaDB con PyMySQL. Las credenciales salen de variables de entorno (ver config.py)."""
import pymysql
import pymysql.cursors
from flask import current_app, g


def conectar(cfg, con_base=True):
    return pymysql.connect(
        host=cfg["DB_HOST"],
        port=cfg["DB_PORT"],
        user=cfg["DB_USER"],
        password=cfg["DB_PASSWORD"],
        database=cfg["DB_NAME"] if con_base else None,
        charset="utf8mb4",
        cursorclass=pymysql.cursors.DictCursor,
        autocommit=False,
    )


def get_db():
    """Una conexión por petición, guardada en flask.g."""
    if "db" not in g:
        g.db = conectar(current_app.config)
    return g.db


def cerrar_db(_exc=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()
