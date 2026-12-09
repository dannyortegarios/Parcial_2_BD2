"""Configuración leída de variables de entorno (con valores por defecto para tu entorno)."""
import os


def cargar_config(extra=None):
    cfg = {
        "DB_HOST": os.environ.get("DB_HOST", "127.0.0.1"),
        "DB_PORT": int(os.environ.get("DB_PORT", "3308")),
        "DB_USER": os.environ.get("DB_USER", "root"),
        "DB_PASSWORD": os.environ.get("DB_PASSWORD", ""),
        "DB_NAME": os.environ.get("DB_NAME", "parcial2_bd2"),
        # minutos de vigencia del token de sesión y del token de recuperación
        "SESION_MINUTOS": int(os.environ.get("SESION_MINUTOS", "60")),
        "RESET_MINUTOS": int(os.environ.get("RESET_MINUTOS", "30")),
        # Sin servidor de correo, en desarrollo la API devuelve el token de recuperación.
        # En producción debe ser "0" y enviarse por correo.
        "EXPONER_TOKEN_RESET": os.environ.get("EXPONER_TOKEN_RESET", "1") == "1",
        # Fecha que el front-end muestra al abrir (la del prototipo). Vacío = hoy.
        "FECHA_INICIAL": os.environ.get("FECHA_INICIAL", "2019-01-07"),
        # Anti fuerza bruta en login
        "LOGIN_MAX_INTENTOS": int(os.environ.get("LOGIN_MAX_INTENTOS", "5")),
        "LOGIN_BLOQUEO_SEG": int(os.environ.get("LOGIN_BLOQUEO_SEG", "300")),
    }
    if extra:
        cfg.update(extra)
    return cfg
