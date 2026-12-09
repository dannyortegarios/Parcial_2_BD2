"""Carga los datos de ejemplo (prototipo + relleno ficticio).

Uso:
    python -m bd.datos           # solo si la base está vacía
    python -m bd.datos --reset   # vacía las tablas y vuelve a cargar (BORRA los datos)

Tarjetas del Lic. Juan Pérez: Pendientes 102, En curso 72, Cerrados 204.
Agenda del 7-ene-2019: exactamente las 7 filas del prototipo.
"""
import random
import sys
from datetime import date, timedelta

import pymysql
from werkzeug.security import generate_password_hash

from config import cargar_config

HASH_METODO = "pbkdf2:sha256"  # las pruebas lo bajan para ir más rápido

# (nombre_completo, usuario, correo, contraseña de DEMOSTRACIÓN, rol, idoneidad, teléfono)
USUARIOS = [
    ("Administrador del Sistema", "admin", "admin@example.com", "Admin2019!", "ADMIN", None, None),
    ("Lic. Juan Pérez", "jperez", "jperez@example.com", "Taller2019!", "ABOGADO", "IDON-0001", "6000-0001"),
    ("Lic. María González", "mgonzalez", "mgonzalez@example.com", "Maria2019!", "ABOGADO", "IDON-0002", "6000-0002"),
    ("Lic. Carlos Ríos", "crios", "crios@example.com", "Carlos2019!", "ABOGADO", "IDON-0003", "6000-0003"),
]

ASEGURADORAS = [  # (nombre, RUC ficticio)
    ("ASSA", "0000-0001-0001"), ("ANCON", "0000-0002-0002"), ("CONANCE", "0000-0003-0003"),
    ("PARTICULAR", "N/A"), ("INTEROCEANICA", "0000-0005-0005"),
]

JUZGADOS = [  # (nombre, ubicación)
    ("JUZGADO 1RO", "PEDREGAL"), ("JUZGADO 3RO", "PEDREGAL"), ("JUZGADO 4TO", "PEDREGAL"),
    ("JUZGADO 5TO", "PEDREGAL"), ("ALCALDIA DE PANAMA", "PANAMÁ"), ("CHITRE", "CHITRÉ"),
]

TIPOS_CASO = [  # (nombre, descripción)
    ("ACCIDENTE DE TRANSITO", "Reclamos por colisiones y daños vehiculares"),
    ("RECLAMO DE SEGURO", "Disputas por cobertura o pago de pólizas"),
    ("DAÑOS Y PERJUICIOS", "Indemnización por daños materiales o morales"),
    ("COBRO DE POLIZA", "Cobro judicial de primas o indemnizaciones"),
    ("CIVIL", "Procesos civiles generales"),
]

# Agenda del 7-ene-2019: (hora, aseguradora, cliente, juzgado, estado, tipo de caso).
# Los estados y tipos NO salen del prototipo: los asigné yo.
AGENDA_7_ENE = [
    ("08:00", "ASSA", "ANTHONY TREJOS", "JUZGADO 5TO", "EN_CURSO", "ACCIDENTE DE TRANSITO"),
    ("08:30", "ANCON", "LUIS MOLINA", "JUZGADO 4TO", "PENDIENTE", "RECLAMO DE SEGURO"),
    ("09:00", "ASSA", "KATHERINE KENT", "JUZGADO 5TO", "EN_CURSO", "ACCIDENTE DE TRANSITO"),
    ("09:30", "CONANCE", "MARTIN ALVARADO", "JUZGADO 1RO", "PENDIENTE", "COBRO DE POLIZA"),
    ("10:00", "PARTICULAR", "JOEL ARAUZ RODRIGUEZ", "JUZGADO 3RO", "EN_CURSO", "DAÑOS Y PERJUICIOS"),
    ("10:30", "INTEROCEANICA", "MICHELLE VEGA", "ALCALDIA DE PANAMA", "PENDIENTE", "RECLAMO DE SEGURO"),
    ("11:00", "ANCON", "CANDICE HENRY", "CHITRE", "EN_CURSO", "CIVIL"),
]

OBJETIVO_JPEREZ = {"PENDIENTE": 102, "EN_CURSO": 72, "CERRADO": 204}
# Expedientes adicionales de los otros licenciados: {usuario: {estado: cantidad}}
EXTRA_OTROS = {"mgonzalez": {"PENDIENTE": 6, "EN_CURSO": 4, "CERRADO": 3},
               "crios": {"PENDIENTE": 3, "EN_CURSO": 5, "CERRADO": 2}}

TABLAS_ORDEN_BORRADO = [
    "audiencias", "expedientes", "clientes", "juzgados", "tipos_caso", "aseguradoras",
    "licenciados", "password_resets", "sesiones", "usuarios",
]


def _es_mysql(conn):
    return not conn.__class__.__module__.startswith("fake_pymysql")


def _id(cur, tabla, columna, valor):
    cur.execute(f"SELECT id FROM {tabla} WHERE {columna} = %s", (valor,))
    return cur.fetchone()["id"]


def vaciar(conn):
    mysql = _es_mysql(conn)
    with conn.cursor() as cur:
        if mysql:
            cur.execute("SET FOREIGN_KEY_CHECKS = 0")
        for t in TABLAS_ORDEN_BORRADO:
            cur.execute(f"DELETE FROM {t}")
        if mysql:
            cur.execute("SET FOREIGN_KEY_CHECKS = 1")
    conn.commit()


def base_vacia(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*) AS n FROM usuarios")
        return cur.fetchone()["n"] == 0


def sembrar(conn):
    """Inserta todos los datos. Devuelve el conteo por estado del Lic. Juan Pérez."""
    rng = random.Random(2019)  # determinista: siempre los mismos datos de relleno
    with conn.cursor() as cur:
        lic_ids = {}
        for nombre, usuario, correo, pwd, rol, idon, tel in USUARIOS:
            cur.execute(
                "INSERT INTO usuarios (nombre_completo, usuario, correo, password_hash, rol) "
                "VALUES (%s,%s,%s,%s,%s)",
                (nombre, usuario, correo, generate_password_hash(pwd, method=HASH_METODO), rol))
            uid = cur.lastrowid
            if rol == "ABOGADO":
                cur.execute("INSERT INTO licenciados (usuario_id, idoneidad, telefono) VALUES (%s,%s,%s)",
                            (uid, idon, tel))
                lic_ids[usuario] = cur.lastrowid

        for nombre, ruc in ASEGURADORAS:
            cur.execute("INSERT INTO aseguradoras (nombre, ruc) VALUES (%s,%s)", (nombre, ruc))
        for nombre, ubic in JUZGADOS:
            cur.execute("INSERT INTO juzgados (nombre, ubicacion) VALUES (%s,%s)", (nombre, ubic))
        for nombre, desc in TIPOS_CASO:
            cur.execute("INSERT INTO tipos_caso (nombre, descripcion) VALUES (%s,%s)", (nombre, desc))

        aseg_ids = [_id(cur, "aseguradoras", "nombre", n) for n, _ in ASEGURADORAS]
        juz_ids = [_id(cur, "juzgados", "nombre", n) for n, _ in JUZGADOS]
        tipo_ids = [_id(cur, "tipos_caso", "nombre", n) for n, _ in TIPOS_CASO]

        def nuevo_expediente(numero, aseg, tipo, juz, cliente_id, lic, estado, desc, apertura, cierre):
            cur.execute(
                "INSERT INTO expedientes (numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, "
                "licenciado_id, estado, descripcion, fecha_apertura, fecha_cierre) "
                "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                (numero, aseg, tipo, juz, cliente_id, lic, estado, desc, apertura, cierre))
            return cur.lastrowid

        def nuevo_cliente(nombre):
            cur.execute("INSERT INTO clientes (nombre) VALUES (%s)", (nombre,))
            return cur.lastrowid

        conteo = {"PENDIENTE": 0, "EN_CURSO": 0, "CERRADO": 0}
        jp = lic_ids["jperez"]

        # --- 7 expedientes del prototipo, con su audiencia el 2019-01-07 ---
        for i, (hora, aseg, cliente, juz, estado, tipo) in enumerate(AGENDA_7_ENE, start=1):
            exp_id = nuevo_expediente(
                f"EXP-DEMO-{i:03d}", _id(cur, "aseguradoras", "nombre", aseg),
                _id(cur, "tipos_caso", "nombre", tipo), _id(cur, "juzgados", "nombre", juz),
                nuevo_cliente(cliente), jp, estado,
                "Expediente de ejemplo del prototipo", "2018-11-15", None)
            cur.execute("INSERT INTO audiencias (expediente_id, fecha_hora, descripcion) VALUES (%s,%s,%s)",
                        (exp_id, f"2019-01-07 {hora}:00", "Audiencia"))
            conteo[estado] += 1

        def relleno(prefijo, lic, estados_total, ya, n_inicio):
            n = n_inicio
            for estado, total in estados_total.items():
                for _ in range(total - ya.get(estado, 0)):
                    n += 1
                    apertura = date(2018, 1, 1) + timedelta(days=rng.randint(0, 330))
                    cierre = apertura + timedelta(days=rng.randint(10, 300)) if estado == "CERRADO" else None
                    exp_id = nuevo_expediente(
                        f"{prefijo}-{n:04d}", rng.choice(aseg_ids), rng.choice(tipo_ids), rng.choice(juz_ids),
                        nuevo_cliente(f"CLIENTE DE PRUEBA {prefijo[-3:]}{n:04d}"), lic, estado,
                        "Dato de relleno ficticio", apertura.isoformat(), cierre.isoformat() if cierre else None)
                    if estado != "CERRADO":  # una audiencia en ene/feb 2019, nunca el 7 de enero
                        while True:
                            d = date(2019, 1, 1) + timedelta(days=rng.randint(0, 58))
                            if d != date(2019, 1, 7):
                                break
                        cur.execute(
                            "INSERT INTO audiencias (expediente_id, fecha_hora, descripcion) VALUES (%s,%s,%s)",
                            (exp_id, f"{d.isoformat()} {rng.randint(8, 15):02d}:00:00", "Audiencia de relleno"))
            return n

        ya = dict(conteo)
        relleno("EXP-REL", jp, OBJETIVO_JPEREZ, ya, 0)
        for estado, total in OBJETIVO_JPEREZ.items():
            conteo[estado] = total
        for usuario, estados in EXTRA_OTROS.items():
            relleno(f"EXP-{usuario[:3].upper()}", lic_ids[usuario], estados, {}, 0)
    conn.commit()
    return conteo


def main():
    cfg = cargar_config()
    reset = "--reset" in sys.argv
    try:
        conn = pymysql.connect(
            host=cfg["DB_HOST"], port=cfg["DB_PORT"], user=cfg["DB_USER"],
            password=cfg["DB_PASSWORD"], database=cfg["DB_NAME"], charset="utf8mb4",
            cursorclass=pymysql.cursors.DictCursor)
    except pymysql.err.OperationalError as e:
        print(f"No pude conectarme: {e}", file=sys.stderr)
        sys.exit(1)
    try:
        if reset:
            vaciar(conn)
        elif not base_vacia(conn):
            print("La base ya tiene datos: no cargo nada (usa --reset para recargar).")
            return
        t = sembrar(conn)
        print(f"Datos cargados. Lic. Juan Pérez: Pendientes {t['PENDIENTE']}, "
              f"En curso {t['EN_CURSO']}, Cerrados {t['CERRADO']}.")
        print("Usuarios de ejemplo: admin / Admin2019!   jperez / Taller2019!")
    finally:
        conn.close()


if __name__ == "__main__":
    main()
