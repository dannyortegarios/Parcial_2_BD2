# Parcial 2 – Base de Datos II: Gestión de expedientes legales

MariaDB + Python (PyMySQL) + Flask (API REST). Módulos: Login, Expedientes, Aseguradoras, Tipos de caso y Licenciados.
Documentación completa: [`docs/DOCUMENTACION.pdf`](docs/DOCUMENTACION.pdf) (fuente en `docs/DOCUMENTACION.md`).

## Correrlo (Mac, zsh)

1. Verifica MariaDB: `docker ps` (contenedor `bd2t2`, puerto 3308; si no está, `docker start bd2t2`).
2. En la terminal de VS Code, dentro de esta carpeta:
   ```bash
   bash iniciar.sh                      # pide la contraseña de root de MariaDB
   ```
   (sin preguntar: `DB_PASSWORD=tuclave bash iniciar.sh`; otro puerto: `DB_PORT=3307 bash iniciar.sh`)
3. Abre <http://127.0.0.1:5000>. Usuarios de ejemplo: `admin` / `Admin2019!` (ADMIN) y `jperez` / `Taller2019!` (ABOGADO).

`iniciar.sh` crea `.venv`, instala `requirements.txt`, crea la base `parcial2_bd2` (tablas y vistas), carga los datos si la base está vacía e inicia Flask.
Si el puerto 5000 está ocupado por AirPlay en macOS: `PORT=5001 bash iniciar.sh`.

## Estructura

```
main.py            punto de entrada (Flask)
connections.py     conexión PyMySQL (credenciales por variables de entorno)
db.py              consultar / consultar_uno / ejecutar (parametrizadas)
config.py          variables de entorno
routes/api.py      login, sesión, recuperar contraseña, agenda, calendario, resumen
routes/modulos.py  Aseguradoras, Tipos de caso, Licenciados, Expedientes y vistas
bd/schema.sql      esquema (10 tablas + 5 vistas)
bd/datos.py        datos de ejemplo      bd/crear_bd.py  aplica el esquema
bd/respaldo.py     genera respaldos      bd/respaldo_parcial2.sql  respaldo incluido
static/            front-end (agenda, calendario, tarjetas, botón +)
tests/             59 pruebas            docs/  documentación, diagrama ER (png, svg, dot, mermaid)
```

## API (prefijo `/api`, JSON, `Authorization: Bearer <token>`)

| Módulo | Consultar | Crear (POST) |
|---|---|---|
| Login | `GET /me` | `/login`, `/logout`, `/password/olvido`, `/password/restablecer` |
| Aseguradoras | `GET /aseguradoras`, `/aseguradoras/<id>` | `/aseguradoras` (ADMIN) |
| Tipos de caso | `GET /tipos-caso`, `/tipos-caso/<id>` | `/tipos-caso` (ADMIN) |
| Licenciados | `GET /licenciados`, `/licenciados/<id>` | `/licenciados` (ADMIN; crea usuario + licenciado) |
| Expedientes | `GET /expedientes` (filtros y paginación), `/expedientes/<id>` | `/expedientes` (con su audiencia) |
| Agenda | `GET /agenda?fecha=`, `/calendario?mes=`, `/resumen` | – |
| Vistas | `GET /vistas/licenciados`, `/vistas/tipos-caso`, `/vistas/aseguradoras` | – |

```bash
TOKEN=$(curl -s -X POST localhost:5000/api/login -H 'Content-Type: application/json' \
  -d '{"usuario":"admin","password":"Admin2019!"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
curl -s -H "Authorization: Bearer $TOKEN" 'localhost:5000/api/expedientes?estado=PENDIENTE&limite=3'
curl -s -X POST localhost:5000/api/aseguradoras -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"nombre":"mapfre","ruc":"0000-9999-0001"}'
```

Errores en JSON: `{"error": {"codigo", "mensaje", "detalles"}}` (400, 401, 403, 404, 409, 429, 500).

## Respaldo de la base

- Incluido: `bd/respaldo_parcial2.sql` (esquema + datos de ejemplo; se generó desde los datos de ejemplo, no desde tu MariaDB).
- Para respaldar TU base: `DB_PASSWORD=tuclave python -m bd.respaldo` o con la herramienta oficial:
  `docker exec bd2t2 mariadb-dump -u root -p --databases parcial2_bd2 > bd/respaldo_mariadb-dump.sql`
- Restaurar en una base vacía: `docker exec -i bd2t2 mariadb -u root -p < bd/respaldo_parcial2.sql`

## Pruebas

```bash
source .venv/bin/activate
python -m pytest -q                                       # rápidas (SQLite + sustituto de PyMySQL)
TEST_MARIADB=1 DB_PASSWORD=tuclave python -m pytest -q    # contra MariaDB real (base parcial2_bd2_test)
```
