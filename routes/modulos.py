"""Módulos: Aseguradoras, Tipos de caso, Licenciados, Expedientes y vistas de resumen.

Cada módulo permite CREAR (POST) y CONSULTAR (GET lista y GET por id).
Crear aseguradoras, tipos de caso y licenciados requiere rol ADMIN.
"""
import re
from datetime import date, datetime

import pymysql
from flask import g, jsonify, request
from werkzeug.security import generate_password_hash

from connections import get_db
from db import consultar, consultar_uno, ejecutar
from routes.api import (ESTADOS, FMT_DT, ApiError, a_texto_dt, a_texto_fecha, bp, cuerpo_json,
                        nombre_juzgado, requiere_admin, requiere_sesion, texto_requerido)

RE_USUARIO = re.compile(r"^[A-Za-z0-9_.-]{3,50}$")
RE_CORREO = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def _validacion(errores, mensaje="Hay datos inválidos."):
    if errores:
        raise ApiError("VALIDACION", mensaje, 400, errores)


def _opcional(datos, campo, maximo, errores):
    v = datos.get(campo)
    if v in (None, ""):
        return None
    if not isinstance(v, str) or len(v.strip()) > maximo:
        errores[campo] = f"Máximo {maximo} caracteres."
        return None
    return v.strip()


def _id_positivo(datos, campo, errores):
    v = datos.get(campo)
    if isinstance(v, bool) or not isinstance(v, int) or v < 1:
        errores[campo] = "Debe ser un id numérico válido."
        return None
    return v


def _entero_arg(nombre, defecto, minimo, maximo):
    crudo = request.args.get(nombre)
    if crudo in (None, ""):
        return defecto
    try:
        v = int(crudo)
    except ValueError:
        raise ApiError("PARAMETRO_INVALIDO", f"'{nombre}' debe ser un número entero.", 400)
    if not minimo <= v <= maximo:
        raise ApiError("PARAMETRO_INVALIDO", f"'{nombre}' debe estar entre {minimo} y {maximo}.", 400)
    return v


def _o_404(fila, que):
    if not fila:
        raise ApiError("NO_ENCONTRADO", f"{que} no existe.", 404)
    return fila


def _like(q):
    return "%" + q.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"


# ================================================================== ASEGURADORAS
@bp.get("/aseguradoras")
@requiere_sesion
def aseguradoras_listar():
    q = (request.args.get("q") or "").strip()
    sql, params = "SELECT id, nombre, ruc, activo FROM aseguradoras WHERE activo = 1", []
    if q:
        sql += " AND nombre LIKE %s"
        params.append(_like(q))
    filas = consultar(sql + " ORDER BY nombre", params)
    return jsonify({"total": len(filas), "aseguradoras": filas})


@bp.get("/aseguradoras/<int:aid>")
@requiere_sesion
def aseguradoras_detalle(aid):
    fila = _o_404(consultar_uno("SELECT id, nombre, ruc, activo FROM aseguradoras WHERE id = %s", (aid,)),
                  "La aseguradora")
    return jsonify({"aseguradora": fila})


@bp.post("/aseguradoras")
@requiere_sesion
@requiere_admin
def aseguradoras_crear():
    datos = cuerpo_json()
    errores = {}
    nombre = texto_requerido(datos, "nombre", 100, errores)
    ruc = texto_requerido(datos, "ruc", 30, errores)
    _validacion(errores)
    nombre = nombre.upper()
    if consultar_uno("SELECT id FROM aseguradoras WHERE nombre = %s", (nombre,)):
        raise ApiError("DUPLICADO", f"Ya existe la aseguradora {nombre}.", 409, {"nombre": "Ya existe."})
    if consultar_uno("SELECT id FROM aseguradoras WHERE ruc = %s", (ruc,)):
        raise ApiError("DUPLICADO", f"Ya existe una aseguradora con el RUC {ruc}.", 409, {"ruc": "Ya existe."})
    db = get_db()
    try:
        nuevo = ejecutar("INSERT INTO aseguradoras (nombre, ruc) VALUES (%s,%s)", (nombre, ruc))
        db.commit()
    except pymysql.err.IntegrityError:
        db.rollback()
        raise ApiError("DUPLICADO", "Nombre o RUC duplicado.", 409)
    return jsonify({"aseguradora": {"id": nuevo, "nombre": nombre, "ruc": ruc, "activo": 1}}), 201


# ================================================================== TIPOS DE CASO
@bp.get("/tipos-caso")
@requiere_sesion
def tipos_listar():
    q = (request.args.get("q") or "").strip()
    sql, params = "SELECT id, nombre, descripcion, activo FROM tipos_caso WHERE activo = 1", []
    if q:
        sql += " AND nombre LIKE %s"
        params.append(_like(q))
    filas = consultar(sql + " ORDER BY nombre", params)
    return jsonify({"total": len(filas), "tipos_caso": filas})


@bp.get("/tipos-caso/<int:tid>")
@requiere_sesion
def tipos_detalle(tid):
    fila = _o_404(consultar_uno("SELECT id, nombre, descripcion, activo FROM tipos_caso WHERE id = %s", (tid,)),
                  "El tipo de caso")
    return jsonify({"tipo_caso": fila})


@bp.post("/tipos-caso")
@requiere_sesion
@requiere_admin
def tipos_crear():
    datos = cuerpo_json()
    errores = {}
    nombre = texto_requerido(datos, "nombre", 80, errores)
    descripcion = _opcional(datos, "descripcion", 255, errores)
    _validacion(errores)
    nombre = nombre.upper()
    if consultar_uno("SELECT id FROM tipos_caso WHERE nombre = %s", (nombre,)):
        raise ApiError("DUPLICADO", f"Ya existe el tipo de caso {nombre}.", 409, {"nombre": "Ya existe."})
    db = get_db()
    try:
        nuevo = ejecutar("INSERT INTO tipos_caso (nombre, descripcion) VALUES (%s,%s)", (nombre, descripcion))
        db.commit()
    except pymysql.err.IntegrityError:
        db.rollback()
        raise ApiError("DUPLICADO", "Nombre duplicado.", 409)
    return jsonify({"tipo_caso": {"id": nuevo, "nombre": nombre, "descripcion": descripcion, "activo": 1}}), 201


# ================================================================== JUZGADOS (solo lectura)
@bp.get("/juzgados")
@requiere_sesion
def juzgados_listar():
    filas = consultar("SELECT id, nombre, ubicacion FROM juzgados WHERE activo = 1 ORDER BY nombre")
    for f in filas:
        f["etiqueta"] = nombre_juzgado(f["nombre"], f["ubicacion"])
    return jsonify({"total": len(filas), "juzgados": filas})


# ================================================================== LICENCIADOS
_SQL_LIC = ("SELECT l.id, u.nombre_completo, u.usuario, u.correo, l.idoneidad, l.telefono, l.activo "
            "FROM licenciados l JOIN usuarios u ON u.id = l.usuario_id")


@bp.get("/licenciados")
@requiere_sesion
def licenciados_listar():
    q = (request.args.get("q") or "").strip()
    sql, params = _SQL_LIC + " WHERE l.activo = 1", []
    if q:
        sql += " AND (u.nombre_completo LIKE %s OR l.idoneidad LIKE %s)"
        params += [_like(q), _like(q)]
    filas = consultar(sql + " ORDER BY u.nombre_completo", params)
    return jsonify({"total": len(filas), "licenciados": filas})


@bp.get("/licenciados/<int:lid>")
@requiere_sesion
def licenciados_detalle(lid):
    fila = _o_404(consultar_uno(_SQL_LIC + " WHERE l.id = %s", (lid,)), "El licenciado")
    return jsonify({"licenciado": fila})


@bp.post("/licenciados")
@requiere_sesion
@requiere_admin
def licenciados_crear():
    datos = cuerpo_json()
    errores = {}
    nombre = texto_requerido(datos, "nombre_completo", 120, errores)
    usuario = texto_requerido(datos, "usuario", 50, errores)
    if usuario and not RE_USUARIO.match(usuario):
        errores["usuario"] = "3 a 50 caracteres: letras, números, punto, guion y guion bajo."
    correo = texto_requerido(datos, "correo", 120, errores)
    if correo and not RE_CORREO.match(correo):
        errores["correo"] = "Correo inválido."
    password = datos.get("password")
    if not isinstance(password, str) or len(password) < 8:
        errores["password"] = "Debe tener al menos 8 caracteres."
    idoneidad = texto_requerido(datos, "idoneidad", 30, errores)
    telefono = _opcional(datos, "telefono", 20, errores)
    _validacion(errores)

    if consultar_uno("SELECT id FROM usuarios WHERE usuario = %s", (usuario,)):
        raise ApiError("DUPLICADO", "El usuario ya existe.", 409, {"usuario": "Ya existe."})
    if consultar_uno("SELECT id FROM usuarios WHERE correo = %s", (correo,)):
        raise ApiError("DUPLICADO", "El correo ya existe.", 409, {"correo": "Ya existe."})
    if consultar_uno("SELECT id FROM licenciados WHERE idoneidad = %s", (idoneidad,)):
        raise ApiError("DUPLICADO", "La idoneidad ya existe.", 409, {"idoneidad": "Ya existe."})

    db = get_db()
    try:  # usuario + licenciado en una sola transacción
        uid = ejecutar(
            "INSERT INTO usuarios (nombre_completo, usuario, correo, password_hash, rol) "
            "VALUES (%s,%s,%s,%s,'ABOGADO')",
            (nombre, usuario, correo, generate_password_hash(password, method="pbkdf2:sha256")))
        lid = ejecutar("INSERT INTO licenciados (usuario_id, idoneidad, telefono) VALUES (%s,%s,%s)",
                       (uid, idoneidad, telefono))
        db.commit()
    except pymysql.err.IntegrityError:
        db.rollback()
        raise ApiError("DUPLICADO", "Usuario, correo o idoneidad duplicados.", 409)
    except Exception:
        db.rollback()
        raise
    return jsonify({"licenciado": {"id": lid, "usuario_id": uid, "nombre_completo": nombre,
                                   "usuario": usuario, "correo": correo, "idoneidad": idoneidad,
                                   "telefono": telefono, "activo": 1}}), 201


# ================================================================== EXPEDIENTES
def _expediente_json(f):
    f = dict(f)
    f["fecha_apertura"] = a_texto_fecha(f["fecha_apertura"])
    f["fecha_cierre"] = a_texto_fecha(f["fecha_cierre"])
    f["juzgado_etiqueta"] = nombre_juzgado(f["juzgado"], f["ubicacion"])
    return f


@bp.get("/expedientes")
@requiere_sesion
def expedientes_listar():
    pagina = _entero_arg("pagina", 1, 1, 100000)
    limite = _entero_arg("limite", 20, 1, 100)
    cond, params = [], []
    estado = request.args.get("estado")
    if estado:
        if estado not in ESTADOS:
            raise ApiError("PARAMETRO_INVALIDO", f"'estado' debe ser uno de: {', '.join(ESTADOS)}.", 400)
        cond.append("v.estado = %s"); params.append(estado)
    for arg, col in (("tipo_caso_id", "v.tipo_caso_id"), ("aseguradora_id", "v.aseguradora_id"),
                     ("juzgado_id", "v.juzgado_id"), ("licenciado_id", "v.licenciado_id")):
        valor = _entero_arg(arg, None, 1, 10**9)
        if valor is not None:
            cond.append(f"{col} = %s"); params.append(valor)
    q = (request.args.get("q") or "").strip()
    if q:
        cond.append("(v.numero LIKE %s OR v.cliente LIKE %s)"); params += [_like(q), _like(q)]
    if g.usuario["rol"] != "ADMIN":  # el abogado solo ve lo suyo
        cond.append("v.licenciado_id = %s"); params.append(g.usuario["licenciado_id"] or 0)
    donde = (" WHERE " + " AND ".join(cond)) if cond else ""
    total = consultar_uno("SELECT COUNT(*) AS n FROM v_expedientes_detalle v" + donde, params)["n"]
    filas = consultar(
        "SELECT v.* FROM v_expedientes_detalle v" + donde + " ORDER BY v.id DESC LIMIT %s OFFSET %s",
        params + [limite, (pagina - 1) * limite])
    return jsonify({"total": int(total), "pagina": pagina, "limite": limite,
                    "expedientes": [_expediente_json(f) for f in filas]})


@bp.get("/expedientes/<int:eid>")
@requiere_sesion
def expedientes_detalle(eid):
    fila = _o_404(consultar_uno("SELECT * FROM v_expedientes_detalle WHERE id = %s", (eid,)), "El expediente")
    if g.usuario["rol"] != "ADMIN" and fila["licenciado_id"] != g.usuario["licenciado_id"]:
        raise ApiError("PROHIBIDO", "Este expediente pertenece a otro licenciado.", 403)
    aud = consultar("SELECT id, fecha_hora, descripcion FROM audiencias WHERE expediente_id = %s "
                    "ORDER BY fecha_hora", (eid,))
    exp = _expediente_json(fila)
    exp["audiencias"] = [{"id": a["id"], "fecha_hora": a_texto_dt(a["fecha_hora"]),
                          "descripcion": a["descripcion"]} for a in aud]
    return jsonify({"expediente": exp})


def _parse_fecha_hora(valor):
    if not isinstance(valor, str):
        return None
    for fmt in ("%Y-%m-%d %H:%M", "%Y-%m-%dT%H:%M", "%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S"):
        try:
            return datetime.strptime(valor.strip(), fmt)
        except ValueError:
            continue
    return None


@bp.post("/expedientes")
@requiere_sesion
def expedientes_crear():
    datos = cuerpo_json()
    errores = {}
    numero = texto_requerido(datos, "numero", 30, errores)
    aseg_id = _id_positivo(datos, "aseguradora_id", errores)
    tipo_id = _id_positivo(datos, "tipo_caso_id", errores)
    juz_id = _id_positivo(datos, "juzgado_id", errores)
    cliente = texto_requerido(datos, "cliente_nombre", 150, errores)
    cedula = _opcional(datos, "cliente_cedula", 20, errores)
    estado = datos.get("estado", "PENDIENTE")
    if estado not in ESTADOS:
        errores["estado"] = f"Debe ser uno de: {', '.join(ESTADOS)}."
    descripcion = datos.get("descripcion")
    if descripcion is not None and (not isinstance(descripcion, str) or len(descripcion) > 2000):
        errores["descripcion"] = "Debe ser texto de máximo 2000 caracteres."
    fh = _parse_fecha_hora(datos.get("fecha_hora"))
    if fh is None:
        errores["fecha_hora"] = "Formato esperado: AAAA-MM-DD HH:MM."
    # Licenciado: el ABOGADO usa el suyo; el ADMIN debe indicarlo.
    if g.usuario["rol"] == "ADMIN":
        lic_id = _id_positivo(datos, "licenciado_id", errores)
    else:
        lic_id = g.usuario["licenciado_id"]
        if not lic_id:
            raise ApiError("PROHIBIDO", "Tu usuario no tiene un licenciado asociado.", 403)
    _validacion(errores, "Hay datos inválidos en el formulario.")

    for tabla, vid, campo in (("aseguradoras", aseg_id, "aseguradora_id"), ("tipos_caso", tipo_id, "tipo_caso_id"),
                              ("juzgados", juz_id, "juzgado_id"), ("licenciados", lic_id, "licenciado_id")):
        if not consultar_uno(f"SELECT id FROM {tabla} WHERE id = %s AND activo = 1", (vid,)):
            raise ApiError("VALIDACION", f"{campo}: no existe o está inactivo.", 400,
                           {campo: "No existe o está inactivo."})
    if consultar_uno("SELECT id FROM expedientes WHERE numero = %s", (numero,)):
        raise ApiError("NUMERO_DUPLICADO", f"Ya existe un expediente con el número {numero}.", 409)

    db = get_db()
    try:  # cliente + expediente + audiencia en una sola transacción
        cliente_id = None
        if cedula:
            existente = consultar_uno("SELECT id FROM clientes WHERE cedula = %s", (cedula,))
            cliente_id = existente["id"] if existente else None
        if cliente_id is None:
            cliente_id = ejecutar("INSERT INTO clientes (nombre, cedula) VALUES (%s,%s)", (cliente.upper(), cedula))
        hoy = date.today().isoformat()
        exp_id = ejecutar(
            "INSERT INTO expedientes (numero, aseguradora_id, tipo_caso_id, juzgado_id, cliente_id, licenciado_id, "
            "estado, descripcion, fecha_apertura, fecha_cierre) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
            (numero, aseg_id, tipo_id, juz_id, cliente_id, lic_id, estado, descripcion, hoy,
             hoy if estado == "CERRADO" else None))
        aud_id = ejecutar("INSERT INTO audiencias (expediente_id, fecha_hora, descripcion) VALUES (%s,%s,%s)",
                          (exp_id, fh.strftime(FMT_DT), "Audiencia"))
        db.commit()
    except pymysql.err.IntegrityError:
        db.rollback()
        raise ApiError("CONFLICTO", "El registro choca con datos existentes (número o cédula duplicados).", 409)
    except Exception:
        db.rollback()
        raise
    return jsonify({"expediente": {"id": exp_id, "numero": numero, "estado": estado, "cliente_id": cliente_id,
                                   "licenciado_id": lic_id, "audiencia_id": aud_id,
                                   "fecha_hora": fh.strftime(FMT_DT)}}), 201


# ================================================================== VISTAS DE RESUMEN
def _numeros(filas):
    for f in filas:
        for k in ("total", "pendientes", "en_curso", "cerrados"):
            f[k] = int(f[k])
    return filas


@bp.get("/vistas/licenciados")
@requiere_sesion
def vista_licenciados():
    filas = consultar("SELECT * FROM v_resumen_licenciado ORDER BY licenciado")
    return jsonify({"vista": "v_resumen_licenciado", "filas": _numeros(filas)})


@bp.get("/vistas/tipos-caso")
@requiere_sesion
def vista_tipos():
    filas = consultar("SELECT * FROM v_resumen_tipo_caso ORDER BY tipo_caso")
    return jsonify({"vista": "v_resumen_tipo_caso", "filas": _numeros(filas)})


@bp.get("/vistas/aseguradoras")
@requiere_sesion
def vista_aseguradoras():
    filas = consultar("SELECT * FROM v_resumen_aseguradora ORDER BY aseguradora")
    return jsonify({"vista": "v_resumen_aseguradora", "filas": _numeros(filas)})
