"""Pruebas de los módulos: Aseguradoras, Tipos de caso, Licenciados, Expedientes y vistas."""

NUEVO = {"numero": "EXP-P2-0001", "aseguradora_id": 1, "tipo_caso_id": 1, "juzgado_id": 1,
         "cliente_nombre": "cliente parcial", "fecha_hora": "2019-02-01 09:00", "estado": "EN_CURSO"}


# ------------------------------------------------------------ aseguradoras
def test_aseguradoras_listar_y_detalle(client, auth):
    j = client.get("/api/aseguradoras", headers=auth).get_json()
    assert j["total"] == 5 and {"id", "nombre", "ruc", "activo"} <= set(j["aseguradoras"][0])
    uno = client.get(f"/api/aseguradoras/{j['aseguradoras'][0]['id']}", headers=auth)
    assert uno.status_code == 200
    assert client.get("/api/aseguradoras/9999", headers=auth).status_code == 404


def test_aseguradoras_filtro_q(client, auth):
    j = client.get("/api/aseguradoras?q=ass", headers=auth).get_json()
    assert [a["nombre"] for a in j["aseguradoras"]] == ["ASSA"]


def test_aseguradoras_crear_admin(client, auth_admin):
    r = client.post("/api/aseguradoras", json={"nombre": "mapfre", "ruc": "0000-9999-0001"}, headers=auth_admin)
    assert r.status_code == 201 and r.get_json()["aseguradora"]["nombre"] == "MAPFRE"
    assert client.get("/api/aseguradoras", headers=auth_admin).get_json()["total"] == 6


def test_aseguradoras_crear_prohibido_para_abogado(client, auth):
    r = client.post("/api/aseguradoras", json={"nombre": "X", "ruc": "1"}, headers=auth)
    assert r.status_code == 403 and r.get_json()["error"]["codigo"] == "PROHIBIDO"


def test_aseguradoras_duplicados_y_validacion(client, auth_admin):
    assert client.post("/api/aseguradoras", json={"nombre": "assa", "ruc": "z-1"}, headers=auth_admin).status_code == 409
    assert client.post("/api/aseguradoras", json={"nombre": "NUEVA", "ruc": "0000-0001-0001"}, headers=auth_admin).status_code == 409
    r = client.post("/api/aseguradoras", json={}, headers=auth_admin)
    assert r.status_code == 400 and set(r.get_json()["error"]["detalles"]) == {"nombre", "ruc"}


def test_aseguradoras_requieren_sesion(client):
    assert client.get("/api/aseguradoras").status_code == 401
    assert client.post("/api/aseguradoras", json={"nombre": "A", "ruc": "1"}).status_code == 401


# ------------------------------------------------------------ tipos de caso
def test_tipos_caso_listar_detalle(client, auth):
    j = client.get("/api/tipos-caso", headers=auth).get_json()
    assert j["total"] == 5
    assert client.get(f"/api/tipos-caso/{j['tipos_caso'][0]['id']}", headers=auth).status_code == 200
    assert client.get("/api/tipos-caso/9999", headers=auth).status_code == 404


def test_tipos_caso_crear(client, auth_admin, auth):
    r = client.post("/api/tipos-caso", json={"nombre": "laboral", "descripcion": "Casos laborales"}, headers=auth_admin)
    assert r.status_code == 201 and r.get_json()["tipo_caso"]["nombre"] == "LABORAL"
    assert client.post("/api/tipos-caso", json={"nombre": "LABORAL"}, headers=auth_admin).status_code == 409
    assert client.post("/api/tipos-caso", json={"nombre": "OTRO"}, headers=auth).status_code == 403
    assert client.post("/api/tipos-caso", json={"nombre": ""}, headers=auth_admin).status_code == 400


# ------------------------------------------------------------ licenciados
def test_licenciados_listar_detalle_sin_hash(client, auth):
    j = client.get("/api/licenciados", headers=auth).get_json()
    assert j["total"] == 3
    assert "password_hash" not in j["licenciados"][0]
    uno = client.get(f"/api/licenciados/{j['licenciados'][0]['id']}", headers=auth).get_json()["licenciado"]
    assert "idoneidad" in uno and "password_hash" not in uno
    assert client.get("/api/licenciados/9999", headers=auth).status_code == 404


NUEVO_LIC = {"nombre_completo": "Lic. Ana Torres", "usuario": "atorres", "correo": "atorres@example.com",
             "password": "ClaveSegura1", "idoneidad": "IDON-0100", "telefono": "6000-0100"}


def test_licenciados_crear_y_puede_iniciar_sesion(client, auth_admin):
    r = client.post("/api/licenciados", json=NUEVO_LIC, headers=auth_admin)
    assert r.status_code == 201, r.get_json()
    assert "password" not in r.get_json()["licenciado"]
    assert client.post("/api/login", json={"usuario": "atorres", "password": "ClaveSegura1"}).status_code == 200


def test_licenciados_crear_restricciones(client, auth_admin, auth):
    assert client.post("/api/licenciados", json=NUEVO_LIC, headers=auth).status_code == 403
    assert client.post("/api/licenciados", json=dict(NUEVO_LIC, usuario="jperez"), headers=auth_admin).status_code == 409
    assert client.post("/api/licenciados", json=dict(NUEVO_LIC, correo="jperez@example.com"), headers=auth_admin).status_code == 409
    assert client.post("/api/licenciados", json=dict(NUEVO_LIC, idoneidad="IDON-0001"), headers=auth_admin).status_code == 409
    r = client.post("/api/licenciados", json={"usuario": "a b", "correo": "mal", "password": "123"}, headers=auth_admin)
    assert r.status_code == 400
    assert {"nombre_completo", "usuario", "correo", "password", "idoneidad"} <= set(r.get_json()["error"]["detalles"])


# ------------------------------------------------------------ expedientes
def test_expedientes_listar_paginacion_y_filtros(client, auth):
    j = client.get("/api/expedientes?limite=5", headers=auth).get_json()
    assert j["total"] == 378 and len(j["expedientes"]) == 5 and j["pagina"] == 1
    pend = client.get("/api/expedientes?estado=PENDIENTE&limite=1", headers=auth).get_json()
    assert pend["total"] == 102
    b = client.get("/api/expedientes?q=TREJOS", headers=auth).get_json()
    assert b["total"] == 1 and b["expedientes"][0]["cliente"] == "ANTHONY TREJOS"
    assert b["expedientes"][0]["tipo_caso"] == "ACCIDENTE DE TRANSITO"


def test_expedientes_parametros_invalidos(client, auth):
    assert client.get("/api/expedientes?estado=XX", headers=auth).status_code == 400
    assert client.get("/api/expedientes?limite=0", headers=auth).status_code == 400
    assert client.get("/api/expedientes?pagina=abc", headers=auth).status_code == 400


def test_expediente_detalle_con_audiencias(client, auth):
    lista = client.get("/api/expedientes?q=EXP-DEMO-001", headers=auth).get_json()["expedientes"]
    e = client.get(f"/api/expedientes/{lista[0]['id']}", headers=auth).get_json()["expediente"]
    assert e["numero"] == "EXP-DEMO-001" and e["audiencias"][0]["fecha_hora"] == "2019-01-07 08:00:00"
    assert e["juzgado_etiqueta"] == "JUZGADO 5TO (PEDREGAL)"
    assert client.get("/api/expedientes/999999", headers=auth).status_code == 404


def test_abogado_solo_ve_sus_expedientes(client, login, auth_admin):
    admin_total = client.get("/api/expedientes?limite=1", headers=auth_admin).get_json()["total"]
    assert admin_total == 378 + 13 + 10
    h = login("mgonzalez", "Maria2019!")
    mine = client.get("/api/expedientes?limite=100", headers=h).get_json()
    assert mine["total"] == 13
    assert client.get("/api/resumen", headers=h).get_json() == {"pendientes": 6, "en_curso": 4, "cerrados": 3}
    assert client.get("/api/agenda?fecha=2019-01-07", headers=h).get_json()["total"] == 0
    # y no puede abrir el de otro licenciado
    ajeno = client.get("/api/expedientes?q=EXP-DEMO-001", headers=auth_admin).get_json()["expedientes"][0]["id"]
    assert client.get(f"/api/expedientes/{ajeno}", headers=h).status_code == 403


def test_expediente_crear_como_abogado_usa_su_licenciado(client, login):
    h = login("crios", "Carlos2019!")
    r = client.post("/api/expedientes", json=dict(NUEVO, licenciado_id=1), headers=h)  # intento de asignar a otro
    assert r.status_code == 201
    lic_id = r.get_json()["expediente"]["licenciado_id"]
    mio = client.get(f"/api/expedientes/{r.get_json()['expediente']['id']}", headers=h).get_json()["expediente"]
    assert mio["licenciado_id"] == lic_id and mio["licenciado"] == "Lic. Carlos Ríos"


def test_expediente_crear_como_admin_exige_licenciado(client, auth_admin):
    r = client.post("/api/expedientes", json=NUEVO, headers=auth_admin)
    assert r.status_code == 400 and "licenciado_id" in r.get_json()["error"]["detalles"]
    assert client.post("/api/expedientes", json=dict(NUEVO, licenciado_id=2), headers=auth_admin).status_code == 201


def test_expediente_crear_requiere_tipo_caso_valido(client, auth):
    sin = {k: v for k, v in NUEVO.items() if k != "tipo_caso_id"}
    r = client.post("/api/expedientes", json=sin, headers=auth)
    assert r.status_code == 400 and "tipo_caso_id" in r.get_json()["error"]["detalles"]
    assert client.post("/api/expedientes", json=dict(NUEVO, tipo_caso_id=9999), headers=auth).status_code == 400


# ------------------------------------------------------------ vistas
def test_vista_licenciados(client, auth):
    filas = client.get("/api/vistas/licenciados", headers=auth).get_json()["filas"]
    jp = [f for f in filas if f["licenciado"] == "Lic. Juan Pérez"][0]
    assert (jp["pendientes"], jp["en_curso"], jp["cerrados"], jp["total"]) == (102, 72, 204, 378)
    assert len(filas) == 3


def test_vista_tipos_y_aseguradoras_suman_todos(client, auth):
    for ruta in ("tipos-caso", "aseguradoras"):
        filas = client.get(f"/api/vistas/{ruta}", headers=auth).get_json()["filas"]
        assert sum(f["total"] for f in filas) == 401
        assert all(f["total"] == f["pendientes"] + f["en_curso"] + f["cerrados"] for f in filas)


def test_vistas_requieren_sesion(client):
    assert client.get("/api/vistas/licenciados").status_code == 401
