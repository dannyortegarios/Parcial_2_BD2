"""Punto de entrada: crea la app Flask, registra la API y sirve el front-end.  Uso: python main.py"""
import os

from flask import Flask, send_from_directory
from werkzeug.exceptions import HTTPException

from config import cargar_config
from connections import cerrar_db

RAIZ = os.path.dirname(os.path.abspath(__file__))


def create_app(extra_config=None):
    app = Flask(__name__, static_folder=os.path.join(RAIZ, "static"), static_url_path="/static")
    app.config.update(cargar_config(extra_config))
    app.json.ensure_ascii = False  # acentos legibles en el JSON
    app.extensions["intentos_login"] = {}
    app.teardown_appcontext(cerrar_db)

    from routes.api import bp, ApiError, respuesta_error
    import routes.modulos  # noqa: F401  (registra los endpoints de los módulos en el blueprint)
    app.register_blueprint(bp)

    @app.route("/")
    def inicio():
        return send_from_directory(app.static_folder, "index.html")

    @app.errorhandler(ApiError)
    def _api_error(e):
        return respuesta_error(e.codigo, e.mensaje, e.status, e.detalles)

    @app.errorhandler(HTTPException)
    def _http_error(e):
        return respuesta_error(e.name.upper().replace(" ", "_"), e.description, e.code)

    @app.errorhandler(Exception)
    def _error_inesperado(e):
        app.logger.exception("Error inesperado")
        return respuesta_error("ERROR_INTERNO", "Ocurrió un error inesperado en el servidor.", 500)

    return app


app = create_app()

if __name__ == "__main__":
    app.run(host="127.0.0.1", port=int(os.environ.get("PORT", "5000")),
            debug=os.environ.get("FLASK_DEBUG", "0") == "1")
