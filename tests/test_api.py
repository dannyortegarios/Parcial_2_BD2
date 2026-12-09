import hashlib

NUEVO = {
    "numero": "EXP-2019-9001", "aseguradora_id": 1, "tipo_caso_id": 1, "juzgado_id": 1,
    "cliente_nombre": "cliente nuevo de prueba", "cliente_cedula": "8-123-456",
    "fecha_hora": "2019-01-07 14:00", "estado": "PENDIENTE", "descripcion": "Prueba automática",
}


# ---------------------------------------------------------------- login / sesión
def test_login_ok_devuelve_token_y_usuario(client):
    r = client.post("/api/login", json={"usuario": "jperez", "password": "Taller2019!"})
    assert r.status_code == 200
    j = r.get_json()
    assert len(j["token"]) > 30
    assert j["usuario"]["nombre_completo"] == "Lic. Juan Pérez"
    assert "password_hash" not in j["usuario"]


def test_login_password_incorrecta_401(client):
    r = client.post("/api/login", json={"usuario": "jperez", "password": "mala"})
    assert r.status_code == 401
    assert r.get_json()["error"]["codigo"] == "CREDENCIALES_INVALIDAS"


def test_login_usuario_inexistente_mismo_mensaje(client):
    r = client.post("/api/login", json={"usuario": "nadie", "password": "x"})
    assert r.status_code == 401
    assert r.get_json()["error"]["mensaje"] == "Usuario o contraseña incorrectos."


def test_login_validacion_400(client):
    r = client.post("/api/login", json={"usuario": ""})
    assert r.status_code == 400
    assert set(r.get_json()["error"]["detalles"]) == {"usuario", "password"}


def test_login_sin_json_400(client):
    r = client.post("/api/login", data="no es json", content_type="text/plain")
    assert r.status_code == 400
    assert r.get_json()["error"]["codigo"] == "JSON_INVALIDO"


def test_login_bloqueo_tras_intentos_fallidos(client):
    for _ in range(3):
        assert client.post("/api/login", json={"usuario": "jperez", "password": "x"}).status_code == 401
    r = client.post("/api/login", json={"usuario": "jperez", "password": "Taller2019!"})
    assert r.status_code == 429


def test_password_guardada_como_hash(app):
    from connections import conectar
    conn = conectar(app.config)
    with conn.cursor() as cur:
        cur.execute("SELECT password_hash FROM usuarios WHERE usuario = %s", ("jperez",))
        h = cur.fetchone()["password_hash"]
    conn.close()
    assert "Taller2019!" not in h and h.startswith("pbkdf2:sha256")


def test_me_requiere_token(client):
    r = client.get("/api/me")
    assert r.status_code == 401
    assert r.get_json()["error"]["codigo"] == "NO_AUTENTICADO"


def test_me_con_token(client, auth):
    r = client.get("/api/me", headers=auth)
    assert r.status_code == 200 and r.get_json()["usuario"]["usuario"] == "jperez"


def test_token_falso_401(client):
    r = client.get("/api/me", headers={"Authorization": "Bearer " + "x" * 40})
    assert r.status_code == 401 and r.get_json()["error"]["codigo"] == "SESION_INVALIDA"


def test_logout_invalida_token(client, auth):
    assert client.post("/api/logout", headers=auth).status_code == 200
    assert client.get("/api/me", headers=auth).status_code == 401


def test_token_expirado(app, client, token):
    from connections import conectar
    conn = conectar(app.config)
    with conn.cursor() as cur:
        cur.execute("UPDATE sesiones SET expira_en = %s WHERE token_hash = %s",
                    ("2000-01-01 00:00:00", hashlib.sha256(token.encode()).hexdigest()))
    conn.commit()
    conn.close()
    r = client.get("/api/me", headers={"Authorization": f"Bearer {token}"})
    assert r.status_code == 401


# ---------------------------------------------------------------- agenda
def test_agenda_7_enero_2019_tiene_las_7_filas_del_prototipo(client, auth):
    r = client.get("/api/agenda?fecha=2019-01-07", headers=auth)
    assert r.status_code == 200
    j = r.get_json()
    assert j["total"] == 7
    filas = [(a["aseguradora"], a["cliente"], a["juzgado"]) for a in j["audiencias"]]
    assert filas == [
        ("ASSA", "ANTHONY TREJOS", "JUZGADO 5TO (PEDREGAL)"),
        ("ANCON", "LUIS MOLINA", "JUZGADO 4TO (PEDREGAL)"),
        ("ASSA", "KATHERINE KENT", "JUZGADO 5TO (PEDREGAL)"),
        ("CONANCE", "MARTIN ALVARADO", "JUZGADO 1RO (PEDREGAL)"),
        ("PARTICULAR", "JOEL ARAUZ RODRIGUEZ", "JUZGADO 3RO (PEDREGAL)"),
        ("INTEROCEANICA", "MICHELLE VEGA", "ALCALDIA DE PANAMA"),
        ("ANCON", "CANDICE HENRY", "CHITRE"),
    ]


def test_agenda_texto_de_fecha_en_espanol(client, auth):
    j = client.get("/api/agenda?fecha=2019-01-07", headers=auth).get_json()
    # El 7-ene-2019 fue lunes (el prototipo dice "Martes": error del prototipo)
    assert j["fecha_texto"] == "Lunes 7 de enero de 2019"


def test_agenda_dia_sin_audiencias(client, auth):
    j = client.get("/api/agenda?fecha=2030-05-05", headers=auth).get_json()
    assert j["total"] == 0 and j["audiencias"] == []


def test_agenda_fecha_invalida_400(client, auth):
    r = client.get("/api/agenda?fecha=07-01-2019", headers=auth)
    assert r.status_code == 400 and r.get_json()["error"]["codigo"] == "FECHA_INVALIDA"


def test_agenda_requiere_sesion(client):
    assert client.get("/api/agenda?fecha=2019-01-07").status_code == 401


# ---------------------------------------------------------------- calendario
def test_calendario_enero_2019_marca_el_7(client, auth):
    j = client.get("/api/calendario?mes=2019-01", headers=auth).get_json()
    assert 7 in j["dias_con_audiencias"]
    assert j["audiencias_por_dia"]["7"] == 7
    assert all(1 <= d <= 31 for d in j["dias_con_audiencias"])


def test_calendario_mes_sin_datos(client, auth):
    assert client.get("/api/calendario?mes=2030-12", headers=auth).get_json()["dias_con_audiencias"] == []


def test_calendario_diciembre_no_se_rompe(client, auth):
    assert client.get("/api/calendario?mes=2019-12", headers=auth).status_code == 200


def test_calendario_mes_invalido(client, auth):
    assert client.get("/api/calendario?mes=2019-13", headers=auth).status_code == 400


# ---------------------------------------------------------------- resumen
def test_resumen_coincide_con_tarjetas_del_prototipo(client, auth):
    assert client.get("/api/resumen", headers=auth).get_json() == {
        "pendientes": 102, "en_curso": 72, "cerrados": 204}


# ---------------------------------------------------------------- catálogos
def test_catalogos(client, auth):
    a = client.get("/api/aseguradoras", headers=auth).get_json()["aseguradoras"]
    j = client.get("/api/juzgados", headers=auth).get_json()["juzgados"]
    assert {x["nombre"] for x in a} == {"ASSA", "ANCON", "CONANCE", "PARTICULAR", "INTEROCEANICA"}
    assert len(j) == 6
    assert "JUZGADO 5TO (PEDREGAL)" in {x["etiqueta"] for x in j}


def test_catalogos_requieren_sesion(client):
    assert client.get("/api/aseguradoras").status_code == 401
    assert client.get("/api/juzgados").status_code == 401


# ---------------------------------------------------------------- crear expediente (+)
def test_crear_expediente_aparece_en_agenda_y_resumen(client, auth):
    r = client.post("/api/expedientes", json=NUEVO, headers=auth)
    assert r.status_code == 201, r.get_json()
    assert r.get_json()["expediente"]["numero"] == "EXP-2019-9001"
    ag = client.get("/api/agenda?fecha=2019-01-07", headers=auth).get_json()
    assert ag["total"] == 8
    assert ag["audiencias"][-1]["cliente"] == "CLIENTE NUEVO DE PRUEBA"   # se guarda en mayúsculas
    assert client.get("/api/resumen", headers=auth).get_json()["pendientes"] == 103


def test_crear_expediente_numero_duplicado_409(client, auth):
    assert client.post("/api/expedientes", json=NUEVO, headers=auth).status_code == 201
    otro = dict(NUEVO, cliente_cedula="9-999-999")
    r = client.post("/api/expedientes", json=otro, headers=auth)
    assert r.status_code == 409 and r.get_json()["error"]["codigo"] == "NUMERO_DUPLICADO"


def test_crear_expediente_reutiliza_cliente_por_cedula(client, auth):
    a = client.post("/api/expedientes", json=NUEVO, headers=auth).get_json()["expediente"]
    b = client.post("/api/expedientes", json=dict(NUEVO, numero="EXP-2019-9002"), headers=auth).get_json()["expediente"]
    assert a["cliente_id"] == b["cliente_id"]


def test_crear_expediente_validaciones(client, auth):
    r = client.post("/api/expedientes", json={}, headers=auth)
    assert r.status_code == 400
    campos = set(r.get_json()["error"]["detalles"])
    assert {"numero", "aseguradora_id", "juzgado_id", "cliente_nombre", "fecha_hora"} <= campos


def test_crear_expediente_estado_y_fecha_invalidos(client, auth):
    r = client.post("/api/expedientes", json=dict(NUEVO, estado="ABIERTO", fecha_hora="mañana"), headers=auth)
    assert r.status_code == 400
    assert set(r.get_json()["error"]["detalles"]) == {"estado", "fecha_hora"}


def test_crear_expediente_aseguradora_inexistente(client, auth):
    r = client.post("/api/expedientes", json=dict(NUEVO, aseguradora_id=9999), headers=auth)
    assert r.status_code == 400 and "aseguradora_id" in r.get_json()["error"]["detalles"]


def test_crear_expediente_sin_sesion(client):
    assert client.post("/api/expedientes", json=NUEVO).status_code == 401


def test_inyeccion_sql_en_login_no_funciona(client):
    r = client.post("/api/login", json={"usuario": "' OR '1'='1", "password": "' OR '1'='1"})
    assert r.status_code == 401


# ---------------------------------------------------------------- recuperar contraseña
def test_flujo_recuperar_contrasena(client):
    r = client.post("/api/password/olvido", json={"identificador": "jperez@example.com"})
    assert r.status_code == 200
    tok = r.get_json()["token_dev"]
    r = client.post("/api/password/restablecer", json={"token": tok, "nueva_password": "NuevaClave123"})
    assert r.status_code == 200
    assert client.post("/api/login", json={"usuario": "jperez", "password": "Taller2019!"}).status_code == 401
    assert client.post("/api/login", json={"usuario": "jperez", "password": "NuevaClave123"}).status_code == 200
    # el token solo sirve una vez
    r = client.post("/api/password/restablecer", json={"token": tok, "nueva_password": "OtraClave456"})
    assert r.status_code == 400 and r.get_json()["error"]["codigo"] == "TOKEN_INVALIDO"


def test_olvido_no_revela_si_el_usuario_existe(client):
    a = client.post("/api/password/olvido", json={"identificador": "jperez"}).get_json()["mensaje"]
    b = client.post("/api/password/olvido", json={"identificador": "fantasma"}).get_json()
    assert a == b["mensaje"] and "token_dev" not in b


def test_restablecer_password_corta_400(client):
    r = client.post("/api/password/restablecer", json={"token": "abc", "nueva_password": "corta"})
    assert r.status_code == 400


# ---------------------------------------------------------------- front y errores genéricos
def test_pagina_principal_se_sirve(client):
    r = client.get("/")
    assert r.status_code == 200 and b"INGRESAR A CUENTA" in r.data


def test_ruta_inexistente_devuelve_json(client):
    r = client.get("/api/no-existe")
    assert r.status_code == 404 and "error" in r.get_json()


def test_metodo_no_permitido_json(client):
    r = client.get("/api/login")
    assert r.status_code == 405 and "error" in r.get_json()
