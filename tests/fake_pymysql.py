"""Sustituto MÍNIMO de PyMySQL respaldado por SQLite, solo para correr las pruebas
en un entorno sin MariaDB. Imita la parte de la API de PyMySQL que usa el proyecto
(connect, cursors.DictCursor, err.IntegrityError, %s como marcador).
NO valida SQL específico de MariaDB: para eso están las pruebas con TEST_MARIADB=1.
"""
import re
import sqlite3
import types


class _Error(Exception):
    pass


class IntegrityError(_Error):
    pass


class OperationalError(_Error):
    pass


err = types.SimpleNamespace(IntegrityError=IntegrityError, OperationalError=OperationalError, Error=_Error)


class _DictCursorMarca:
    pass


cursors = types.SimpleNamespace(DictCursor=_DictCursorMarca)


class _Cursor:
    def __init__(self, conn):
        self._c = conn._sq.cursor()
        self.lastrowid = None
        self.rowcount = -1

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self._c.close()

    def execute(self, sql, params=()):
        sql = re.sub(r"%s", "?", sql)
        try:
            self._c.execute(sql, tuple(params))
        except sqlite3.IntegrityError as e:
            raise IntegrityError(1062, str(e))
        self.lastrowid = self._c.lastrowid
        self.rowcount = self._c.rowcount
        return self.rowcount

    def fetchone(self):
        r = self._c.fetchone()
        return dict(r) if r is not None else None

    def fetchall(self):
        return [dict(r) for r in self._c.fetchall()]


class _Connection:
    def __init__(self, ruta):
        self._sq = sqlite3.connect(ruta)
        self._sq.row_factory = sqlite3.Row
        self._sq.execute("PRAGMA foreign_keys = ON")

    def cursor(self):
        return _Cursor(self)

    def commit(self):
        self._sq.commit()

    def rollback(self):
        self._sq.rollback()

    def close(self):
        self._sq.close()


RUTA_BD = {"ruta": ":memory:"}


def connect(**kwargs):
    return _Connection(RUTA_BD["ruta"])
