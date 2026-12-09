"""Fixtures de pytest.

Modo por defecto: base SQLite en archivo temporal + sustituto de PyMySQL (rápido, sin servidor).
Modo MariaDB real:  TEST_MARIADB=1 pytest   (usa la base 'parcial2_bd2_test'; NUNCA toca 'parcial2_bd2').
"""
import os
import sqlite3
import sys

import pytest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, RAIZ)
sys.path.insert(0, os.path.join(RAIZ, "tests"))

USAR_MARIADB = os.environ.get("TEST_MARIADB") == "1"

if not USAR_MARIADB:
    import fake_pymysql
    sys.modules["pymysql"] = fake_pymysql
    sys.modules["pymysql.cursors"] = fake_pymysql.cursors
    sys.modules["pymysql.err"] = fake_pymysql.err

from bd import datos as seed  # noqa: E402  (después de preparar pymysql)
seed.HASH_METODO = "pbkdf2:sha256:1000"  # pruebas rápidas; en producción son 600 000 iteraciones
from main import create_app  # noqa: E402
from config import cargar_config  # noqa: E402


@pytest.fixture()
def app(tmp_path):
    extra = {"TESTING": True, "LOGIN_MAX_INTENTOS": 3, "LOGIN_BLOQUEO_SEG": 60}
    if USAR_MARIADB:
        from bd import crear_bd as bd_init
        import pymysql
        cfg = cargar_config()
        cfg["DB_NAME"] = "parcial2_bd2_test"
        conn0 = pymysql.connect(host=cfg["DB_HOST"], port=cfg["DB_PORT"], user=cfg["DB_USER"],
                                password=cfg["DB_PASSWORD"], autocommit=True)
        with conn0.cursor() as cur:
            cur.execute("DROP DATABASE IF EXISTS parcial2_bd2_test")
        conn0.close()
        bd_init.aplicar_schema(cfg, "parcial2_bd2_test")
        extra["DB_NAME"] = "parcial2_bd2_test"
        flask_app = create_app(extra)
        from connections import conectar
        conn = conectar(flask_app.config)
    else:
        import fake_pymysql
        fake_pymysql.RUTA_BD["ruta"] = str(tmp_path / "test.db")
        c = sqlite3.connect(fake_pymysql.RUTA_BD["ruta"])
        with open(os.path.join(RAIZ, "tests", "schema_sqlite.sql"), encoding="utf-8") as f:
            c.executescript(f.read())
        # Las vistas se cargan desde el schema.sql real (sintaxis portable a SQLite)
        with open(os.path.join(RAIZ, "bd", "schema.sql"), encoding="utf-8") as f:
            vistas = f.read()
        vistas = vistas[vistas.index("-- Vista 1"):].replace("CREATE OR REPLACE VIEW", "CREATE VIEW")
        c.executescript(vistas)
        c.close()
        flask_app = create_app(extra)
        conn = fake_pymysql.connect()
    seed.sembrar(conn)
    conn.close()
    return flask_app


@pytest.fixture()
def client(app):
    return app.test_client()


@pytest.fixture()
def login(client):
    """Devuelve una función login(usuario, password) -> cabeceras Authorization."""
    def _login(usuario, password):
        r = client.post("/api/login", json={"usuario": usuario, "password": password})
        assert r.status_code == 200, r.get_json()
        return {"Authorization": "Bearer " + r.get_json()["token"]}
    return _login


@pytest.fixture()
def auth_admin(login):
    return login("admin", "Admin2019!")


@pytest.fixture()
def token(client):
    r = client.post("/api/login", json={"usuario": "jperez", "password": "Taller2019!"})
    assert r.status_code == 200
    return r.get_json()["token"]


@pytest.fixture()
def auth(token):
    return {"Authorization": f"Bearer {token}"}
