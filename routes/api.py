"""API REST del sistema de expedientes. Prefijo: /api"""
import hashlib
import re
import secrets
import time
import unicodedata
from datetime import date, datetime, timedelta, timezone
from functools import wraps

import pymysql
from flask import Blueprint, current_app, g, jsonify, request
from werkzeug.security import check_password_hash, generate_password_hash

from connections import get_db
from db import consultar, consultar_uno, ejecutar

bp = Blueprint("api", __name__, url_prefix="/api")

DIAS = ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]
MESES = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
         "septiembre", "octubre", "noviembre", "diciembre"]
ESTADOS = ("PENDIENTE", "EN_CURSO", "CERRADO")
FMT_DT = "%Y-%m-%d %H:%M:%S"


# ------------------------------------------------------------------ utilidades
class ApiError(Exception):
    def __init__(self, codigo, mensaje, status=400, detalles=None):
        super().__init__(mensaje)
        self.codigo, self.mensaje, self.status, self.detalles = codigo, mensaje, status, detalles


def respuesta_error(codigo, mensaje, status, detalles=None):
    cuerpo = {"error": {"codigo": codigo, "mensaje": mensaje}}
    if detalles:
        cuerpo["error"]["detalles"] = detalles
    return jsonify(cuerpo), status


def ahora_utc():
    return datetime.now(timezone.utc).replace(tzinfo=None)


def a_texto_dt(v):
    """DATETIME de MariaDB (datetime) o texto -> 'YYYY-MM-DD HH:MM:SS'."""
    return v.strftime(FMT_DT) if hasattr(v, "strftime") else str(v)


def a_texto_fecha(v):
    return v.strftime("%Y-%m-%d") if hasattr(v, "strftime") else (None if v is None else str(v)[:10])


def sha256(texto):
    return hashlib.sha256(texto.encode("utf-8")).hexdigest()


def sin_acentos(s):
    return "".join(c for c in unicodedata.normalize("NFD", s) if unicodedata.category(c) != "Mn").upper()


def texto_fecha(d):
    return f"{DIAS[d.weekday()].capitalize()} {d.day} de {MESES[d.month - 1]} de {d.year}"


def nombre_juzgado(nombre, ubicacion):
    """'JUZGADO 5TO' + 'PEDREGAL' -> 'JUZGADO 5TO (PEDREGAL)'; si la ubicación ya está en el nombre, no se repite."""
    if sin_acentos(ubicacion) in sin_acentos(nombre):
        return nombre
    return f"{nombre} ({ubicacion})"


def cuerpo_json():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        raise ApiError("JSON_INVALIDO", "El cuerpo debe ser un objeto JSON.", 400)
    return datos


def texto_requerido(datos, campo, maximo, errores, minimo=1):
    v = datos.get(campo)
    if not isinstance(v, str) or len(v.strip()) < minimo:
        errores[campo] = "Es obligatorio."
        return None
    v = v.strip()
    if len(v) > maximo:
        errores[campo] = f"Máximo {maximo} caracteres."
        return None
    return v


def parse_fecha(valor, campo="fecha"):
    try:
        return datetime.strptime(valor or "", "%Y-%m-%d").date()
    except ValueError:
        raise ApiError("FECHA_INVALIDA", f"'{campo}' debe tener formato AAAA-MM-DD.", 400)


# ------------------------------------------------------------------ autenticación
def requiere_sesion(f):
    @wraps(f)
    def envoltura(*args, **kwargs):
        cab = request.headers.get("Authorization", "")
        if not cab.startswith("Bearer ") or len(cab) < 20:
            raise ApiError("NO_AUTENTICADO", "Falta el token de sesión (Authorization: Bearer ...).", 401)
        token = cab[7:].strip()
        fila = consultar_uno(
            "SELECT u.id, u.nombre_completo, u.usuario, u.correo, u.rol, s.expira_en, l.id AS licenciado_id "
            "FROM sesiones s JOIN usuarios u ON u.id = s.usuario_id "
            "LEFT JOIN licenciados l ON l.usuario_id = u.id "
            "WHERE s.token_hash = %s AND s.expira_en > %s AND u.activo = 1",
            (sha256(token), ahora_utc().strftime(FMT_DT)),
        )
        if not fila:
            raise ApiError("SESION_INVALIDA", "La sesión no existe o expiró. Inicia sesión de nuevo.", 401)
        g.usuario = fila
        g.token_hash = sha256(token)
        return f(*args, **kwargs)
    return envoltura


def _bloqueado(clave):
    intentos = current_app.extensions["intentos_login"].get(clave)
    if intentos and intentos["hasta"] > time.time():
        return int(intentos["hasta"] - time.time())
    return 0


def _registrar_fallo(clave):
    cfg = current_app.config
    d = current_app.extensions["intentos_login"]
    reg = d.setdefault(clave, {"n": 0, "hasta": 0})
    if reg["hasta"] and reg["hasta"] <= time.time():
        reg["n"], reg["hasta"] = 0, 0
    reg["n"] += 1
    if reg["n"] >= cfg["LOGIN_MAX_INTENTOS"]:
        reg["hasta"] = time.time() + cfg["LOGIN_BLOQUEO_SEG"]
        reg["n"] = 0


def _usuario_publico(u):
    return {"id": u["id"], "nombre_completo": u["nombre_completo"], "usuario": u["usuario"],
            "correo": u["correo"], "rol": u["rol"]}


def requiere_admin(f):
    """Debe usarse DEBAJO de @requiere_sesion."""
    @wraps(f)
    def envoltura(*args, **kwargs):
        if g.usuario["rol"] != "ADMIN":
            raise ApiError("PROHIBIDO", "Esta operación requiere rol ADMIN.", 403)
        return f(*args, **kwargs)
    return envoltura


@bp.post("/login")
def login():
    datos = cuerpo_json()
    errores = {}
    usuario = texto_requerido(datos, "usuario", 50, errores)
    password = datos.get("password")
    if not isinstance(password, str) or not password:
        errores["password"] = "Es obligatorio."
    if errores:
        raise ApiError("VALIDACION", "Datos de acceso incompletos.", 400, errores)

    clave = f"{(usuario or '').lower()}|{request.remote_addr}"
    espera = _bloqueado(clave)
    if espera:
        raise ApiError("DEMASIADOS_INTENTOS", f"Demasiados intentos fallidos. Espera {espera} s.", 429)

    u = consultar_uno("SELECT * FROM usuarios WHERE usuario = %s AND activo = 1", (usuario,))
    # Se verifica un hash aunque el usuario no exista para no filtrar su existencia por tiempo.
    hash_ref = u["password_hash"] if u else generate_password_hash("x", method="pbkdf2:sha256")
    if not check_password_hash(hash_ref, password) or not u:
        _registrar_fallo(clave)
        raise ApiError("CREDENCIALES_INVALIDAS", "Usuario o contraseña incorrectos.", 401)

    current_app.extensions["intentos_login"].pop(clave, None)
    token = secrets.token_urlsafe(32)
    ahora = ahora_utc()
    expira = ahora + timedelta(minutes=current_app.config["SESION_MINUTOS"])
    ejecutar("DELETE FROM sesiones WHERE expira_en <= %s", (ahora.strftime(FMT_DT),))  # limpieza
    ejecutar("INSERT INTO sesiones (usuario_id, token_hash, creado_en, expira_en) VALUES (%s,%s,%s,%s)",
             (u["id"], sha256(token), ahora.strftime(FMT_DT), expira.strftime(FMT_DT)))
    get_db().commit()
    return jsonify({"token": token, "expira_en": expira.strftime(FMT_DT) + " UTC",
                    "usuario": _usuario_publico(u)})


@bp.get("/me")
@requiere_sesion
def me():
    return jsonify({"usuario": _usuario_publico(g.usuario)})


@bp.post("/logout")
@requiere_sesion
def logout():
    ejecutar("DELETE FROM sesiones WHERE token_hash = %s", (g.token_hash,))
    get_db().commit()
    return jsonify({"mensaje": "Sesión cerrada."})


# ------------------------------------------------------------------ recuperar contraseña
@bp.post("/password/olvido")
def password_olvido():
    datos = cuerpo_json()
    errores = {}
    ident = texto_requerido(datos, "identificador", 120, errores)
    if errores:
        raise ApiError("VALIDACION", "Indica tu usuario o correo.", 400, errores)
    u = consultar_uno("SELECT id FROM usuarios WHERE (usuario = %s OR correo = %s) AND activo = 1",
                      (ident, ident))
    respuesta = {"mensaje": "Si la cuenta existe, se enviaron instrucciones para restablecer la contraseña."}
    if u:
        token = secrets.token_urlsafe(32)
        expira = ahora_utc() + timedelta(minutes=current_app.config["RESET_MINUTOS"])
        ejecutar("INSERT INTO password_resets (usuario_id, token, expira_en) VALUES (%s,%s,%s)",
                 (u["id"], sha256(token), expira.strftime(FMT_DT)))
        get_db().commit()
        if current_app.config["EXPONER_TOKEN_RESET"]:
            respuesta["token_dev"] = token  # solo desarrollo: aquí iría el envío por correo
    return jsonify(respuesta)


@bp.post("/password/restablecer")
def password_restablecer():
    datos = cuerpo_json()
    errores = {}
    token = texto_requerido(datos, "token", 200, errores)
    nueva = datos.get("nueva_password")
    if not isinstance(nueva, str) or len(nueva) < 8:
        errores["nueva_password"] = "Debe tener al menos 8 caracteres."
    if errores:
        raise ApiError("VALIDACION", "Datos inválidos.", 400, errores)
    fila = consultar_uno(
        "SELECT id, usuario_id FROM password_resets WHERE token = %s AND usado = 0 AND expira_en > %s",
        (sha256(token), ahora_utc().strftime(FMT_DT)))
    if not fila:
        raise ApiError("TOKEN_INVALIDO", "El token no existe, ya se usó o expiró.", 400)
    ejecutar("UPDATE usuarios SET password_hash = %s WHERE id = %s",
             (generate_password_hash(nueva, method="pbkdf2:sha256"), fila["usuario_id"]))
    ejecutar("UPDATE password_resets SET usado = 1 WHERE id = %s", (fila["id"],))
    ejecutar("DELETE FROM sesiones WHERE usuario_id = %s", (fila["usuario_id"],))  # cierra sesiones abiertas
    get_db().commit()
    return jsonify({"mensaje": "Contraseña actualizada. Ya puedes iniciar sesión."})


# ------------------------------------------------------------------ agenda, calendario, resumen
def _filtro_abogado(alias="e"):
    """ADMIN ve todo; ABOGADO solo los expedientes de su licenciado."""
    if g.usuario["rol"] == "ADMIN":
        return "", []
    return f" AND {alias}.licenciado_id = %s", [g.usuario["licenciado_id"] or 0]


@bp.get("/agenda")
@requiere_sesion
def agenda():
    d = parse_fecha(request.args.get("fecha") or date.today().isoformat())
    sig = d + timedelta(days=1)
    extra, params_extra = _filtro_abogado("v")
    filas = consultar(
        "SELECT v.audiencia_id, v.fecha_hora, v.expediente_id, v.numero, v.estado, v.aseguradora, "
        "v.cliente, v.juzgado, v.ubicacion FROM v_agenda_dia v "
        "WHERE v.fecha_hora >= %s AND v.fecha_hora < %s" + extra +
        " ORDER BY v.fecha_hora, v.audiencia_id",
        [f"{d.isoformat()} 00:00:00", f"{sig.isoformat()} 00:00:00"] + params_extra)
    items = [{
        "audiencia_id": f["audiencia_id"],
        "expediente_id": f["expediente_id"],
        "numero": f["numero"],
        "estado": f["estado"],
        "hora": a_texto_dt(f["fecha_hora"])[11:16],
        "aseguradora": f["aseguradora"],
        "cliente": f["cliente"],
        "juzgado": nombre_juzgado(f["juzgado"], f["ubicacion"]),
    } for f in filas]
    return jsonify({"fecha": d.isoformat(), "fecha_texto": texto_fecha(d),
                    "total": len(items), "audiencias": items})


@bp.get("/calendario")
@requiere_sesion
def calendario():
    mes = request.args.get("mes") or date.today().strftime("%Y-%m")
    if not re.fullmatch(r"\d{4}-(0[1-9]|1[0-2])", mes):
        raise ApiError("MES_INVALIDO", "'mes' debe tener formato AAAA-MM.", 400)
    anio, m = int(mes[:4]), int(mes[5:])
    ini = date(anio, m, 1)
    fin = date(anio + (m == 12), 1 if m == 12 else m + 1, 1)
    extra, params_extra = _filtro_abogado()
    filas = consultar(
        "SELECT a.fecha_hora FROM audiencias a JOIN expedientes e ON e.id = a.expediente_id "
        "WHERE a.fecha_hora >= %s AND a.fecha_hora < %s" + extra,
        [f"{ini.isoformat()} 00:00:00", f"{fin.isoformat()} 00:00:00"] + params_extra)
    conteo = {}
    for f in filas:
        dia = int(a_texto_dt(f["fecha_hora"])[8:10])
        conteo[dia] = conteo.get(dia, 0) + 1
    return jsonify({"mes": mes, "dias_con_audiencias": sorted(conteo),
                    "audiencias_por_dia": {str(k): conteo[k] for k in sorted(conteo)}})


@bp.get("/resumen")
@requiere_sesion
def resumen():
    extra, params_extra = _filtro_abogado()
    filas = consultar("SELECT e.estado, COUNT(*) AS total FROM expedientes e WHERE 1=1" + extra +
                      " GROUP BY e.estado", params_extra)
    tot = {f["estado"]: int(f["total"]) for f in filas}
    return jsonify({"pendientes": tot.get("PENDIENTE", 0), "en_curso": tot.get("EN_CURSO", 0),
                    "cerrados": tot.get("CERRADO", 0)})


# ------------------------------------------------------------------ configuración pública del front
@bp.get("/config")
def config_publica():
    return jsonify({"fecha_inicial": current_app.config["FECHA_INICIAL"] or date.today().isoformat()})
