# Parcial 2 – Base de Datos II
## Sistema de gestión de expedientes legales

**Estudiante:** Daniel Ortega  
**Fecha:** Miércoles 9 de diciembre de 2026  
**Tecnologías:** MariaDB · Python · PyMySQL · Flask (API REST)  
**Módulos:** Login · Expedientes · Aseguradoras · Tipos de caso · Licenciados (abogados)  
**Repositorio:** https://github.com/dannyortegarios/Parcial_2_BD2

---

# 1. Introducción y alcance

El sistema administra los expedientes legales de un despacho de abogados que litiga casos contra aseguradoras. Cada expediente pertenece a un cliente, a una aseguradora, a un tipo de caso, a un juzgado y a un licenciado (abogado), y puede tener audiencias que alimentan la agenda del día.

El parcial parte del taller anterior (login y agenda del día) y lo extiende con los módulos **Aseguradoras**, **Tipos de caso** y **Licenciados**, con diseño formal de la base de datos, normalización, vistas SQL y una API REST con las operaciones de **crear** y **consultar**.

**Supuestos tomados.** El prototipo que se tuvo a mano solo mostraba el login y la agenda del día; las pantallas de Tipos de caso y Licenciados no estaban disponibles, por lo que sus campos se diseñaron con criterio propio (por ejemplo, la idoneidad profesional del abogado y la descripción del tipo de caso). Si el prototipo definitivo pide otros campos, se agregan columnas sin alterar el resto del diseño.

# 2. Diseño de la base de datos

La base se llama `parcial2_bd2` (MariaDB, motor InnoDB, `utf8mb4`). Está formada por 10 tablas y 5 vistas.

| Tabla | Propósito | Claves e integridad |
|---|---|---|
| `usuarios` | Cuentas de acceso (módulo Login) | `usuario` y `correo` únicos; `password_hash` (nunca texto plano); `rol` ADMIN/ABOGADO; baja lógica con `activo` |
| `sesiones` | Token de sesión con expiración | Se guarda solo el SHA-256 del token; `expira_en` indexado; se borra con el usuario (CASCADE) |
| `password_resets` | Recuperación de contraseña | Token (hash) único, de un solo uso (`usado`) y con vencimiento |
| `licenciados` | Datos profesionales del abogado (módulo Licenciado) | `usuario_id` único (relación 1 a 1 con `usuarios`); `idoneidad` única |
| `aseguradoras` | Catálogo de aseguradoras | `nombre` y `ruc` únicos (`N/A` para PARTICULAR) |
| `tipos_caso` | Catálogo de tipos de caso | `nombre` único |
| `juzgados` | Catálogo de juzgados | `nombre` único; `ubicacion` |
| `clientes` | Partes demandantes | `cedula` opcional y única |
| `expedientes` | Corazón del sistema | `numero` único; 5 llaves foráneas; `estado` ENUM (PENDIENTE, EN_CURSO, CERRADO); `CHECK (fecha_cierre >= fecha_apertura)`; índices por estado, licenciado y tipo de caso |
| `audiencias` | Agenda | Llave foránea a `expedientes` (CASCADE); índice por `fecha_hora` |

**Decisiones de diseño**

- **Licenciado separado de usuario.** Un licenciado es un usuario con datos profesionales; por eso `licenciados` guarda solo lo propio (idoneidad, teléfono) y el nombre y el correo viven únicamente en `usuarios`. Así no hay datos duplicados.
- **Baja lógica** (`activo`) en usuarios, licenciados y catálogos: no se borra información que otros registros referencian.
- **Sin CASCADE en las tablas de negocio.** Un catálogo no puede borrarse si tiene expedientes; solo se desactiva. CASCADE se usa únicamente en datos dependientes y temporales (sesiones, resets, audiencias).
- **Seguridad en la base:** contraseñas con hash PBKDF2-SHA256 y tokens guardados como hash.
- **Rendimiento:** los índices responden a las consultas más frecuentes (agenda por rango de fecha, conteos por estado, filtros por licenciado y tipo de caso).

# 3. Diagrama entidad-relación

![Diagrama entidad-relación](diagrama_er.png)

**Cardinalidades**

| Relación | Cardinalidad |
|---|---|
| usuarios – sesiones | 1 : N |
| usuarios – password_resets | 1 : N |
| usuarios – licenciados | 1 : 0..1 (un usuario ABOGADO tiene un licenciado; un ADMIN no) |
| licenciados – expedientes | 1 : N |
| aseguradoras – expedientes | 1 : N |
| tipos_caso – expedientes | 1 : N |
| juzgados – expedientes | 1 : N |
| clientes – expedientes | 1 : N |
| expedientes – audiencias | 1 : N |

El mismo diagrama en formato Mermaid está en `docs/diagrama_bd.md`, y el código Graphviz en `docs/diagrama_er.dot`.

# 4. Normalización (1FN, 2FN y 3FN)

Se parte de una tabla plana, como la que saldría de transcribir el prototipo a una hoja de cálculo:

`expediente_plano(numero, fecha_apertura, estado, cliente_nombre, cliente_cedula, aseguradora_nombre, aseguradora_ruc, tipo_caso_nombre, tipo_caso_descripcion, juzgado_nombre, juzgado_ubicacion, licenciado_nombre, licenciado_correo, licenciado_idoneidad, licenciado_telefono, audiencias)`

**Primera forma normal (1FN): valores atómicos y sin grupos repetidos.**
El campo `audiencias` guardaba varias fechas en una celda (grupo repetido). Se separa en la tabla `audiencias`, con una fila por audiencia y una llave foránea al expediente. Además, cada tabla recibe una llave primaria propia (`id`).

**Segunda forma normal (2FN): sin dependencias parciales de la llave.**
Si la llave de la tabla plana fuera compuesta (`numero` + `fecha_hora` de la audiencia), los datos del cliente, la aseguradora, el tipo de caso, el juzgado y el licenciado dependerían solo de `numero`, es decir, de parte de la llave. Al separar `audiencias` en su propia tabla, `expedientes` queda con llave simple y todos sus atributos dependen de ella completa.

**Tercera forma normal (3FN): sin dependencias transitivas.**
En `expedientes` había atributos que no dependían de la llave, sino de otro atributo no clave:

| Dependencia transitiva | Solución |
|---|---|
| `aseguradora_nombre → aseguradora_ruc` | Tabla `aseguradoras` |
| `tipo_caso_nombre → tipo_caso_descripcion` | Tabla `tipos_caso` |
| `juzgado_nombre → juzgado_ubicacion` | Tabla `juzgados` |
| `cliente_cedula → cliente_nombre` | Tabla `clientes` |
| `licenciado_idoneidad → licenciado_telefono` y datos de cuenta | Tablas `licenciados` y `usuarios` |

Después de la normalización, `expedientes` solo conserva atributos que dependen directamente de su llave (número, estado, descripción, fechas) más las llaves foráneas.

**Resultado.** Las 10 tablas cumplen 3FN: cada dato se guarda una sola vez (por ejemplo, el RUC de una aseguradora se corrige en un único lugar), se evitan anomalías de inserción, actualización y borrado, y la integridad se garantiza con llaves foráneas y restricciones `UNIQUE`. Para leer los datos reunidos se usan **vistas** (sección 6), en lugar de desnormalizar las tablas.

# 5. Integración con Python (PyMySQL)

- `connections.py` abre la conexión con **PyMySQL**. Las credenciales **no están en el código**: se leen de variables de entorno (`DB_HOST`, `DB_PORT`=3308, `DB_USER`, `DB_PASSWORD`, `DB_NAME`) mediante `config.py`.
- Se abre **una conexión por petición** (guardada en `flask.g`) y se cierra al terminar (`teardown_appcontext`).
- `db.py` ofrece `consultar`, `consultar_uno` y `ejecutar`, siempre con **consultas parametrizadas** (`%s` más una tupla de valores), lo que evita la inyección SQL.
- Las altas que tocan varias tablas usan **transacciones**: crear un expediente inserta cliente, expediente y audiencia, y hace `commit` solo si todo salió bien; ante un error, `rollback`. Crear un licenciado inserta usuario y licenciado de la misma forma.
- `bd/crear_bd.py` aplica `bd/schema.sql`; `bd/datos.py` carga datos de ejemplo (con contraseñas en hash); `bd/respaldo.py` genera el respaldo.

# 6. Vistas SQL

Se implementaron **5 vistas** (el mínimo era 3), todas usadas por la API:

**`v_agenda_dia`** – audiencias con aseguradora, cliente, juzgado y licenciado (agenda del día).

```sql
CREATE OR REPLACE VIEW v_agenda_dia AS
SELECT a.id AS audiencia_id, a.fecha_hora, e.id AS expediente_id, e.numero, e.estado,
       e.licenciado_id, s.nombre AS aseguradora, c.nombre AS cliente,
       j.nombre AS juzgado, j.ubicacion AS ubicacion
FROM audiencias a
JOIN expedientes  e ON e.id = a.expediente_id
JOIN aseguradoras s ON s.id = e.aseguradora_id
JOIN clientes     c ON c.id = e.cliente_id
JOIN juzgados     j ON j.id = e.juzgado_id;
```

**`v_expedientes_detalle`** – cada expediente con los nombres de aseguradora, tipo de caso, juzgado, cliente y licenciado (6 tablas unidas). Alimenta `GET /api/expedientes`.

**`v_resumen_licenciado`** – total, pendientes, en curso y cerrados por licenciado (carga de trabajo).

```sql
CREATE OR REPLACE VIEW v_resumen_licenciado AS
SELECT l.id AS licenciado_id, u.nombre_completo AS licenciado, l.idoneidad,
       COUNT(e.id) AS total,
       COALESCE(SUM(CASE WHEN e.estado = 'PENDIENTE' THEN 1 ELSE 0 END), 0) AS pendientes,
       COALESCE(SUM(CASE WHEN e.estado = 'EN_CURSO'  THEN 1 ELSE 0 END), 0) AS en_curso,
       COALESCE(SUM(CASE WHEN e.estado = 'CERRADO'   THEN 1 ELSE 0 END), 0) AS cerrados
FROM licenciados l
JOIN usuarios u ON u.id = l.usuario_id
LEFT JOIN expedientes e ON e.licenciado_id = l.id
GROUP BY l.id, u.nombre_completo, l.idoneidad;
```

**`v_resumen_tipo_caso`** y **`v_resumen_aseguradora`** – el mismo resumen por tipo de caso y por aseguradora. Usan `LEFT JOIN`, de modo que también aparecen los que todavía no tienen expedientes.

# 7. API REST con Flask

Todas las rutas empiezan con `/api` y responden JSON. Salvo `/login`, `/password/*` y `/config`, requieren el encabezado `Authorization: Bearer <token>`. El token vence a los 60 minutos.

| Módulo | Consultar | Crear | Permiso para crear |
|---|---|---|---|
| Login | `GET /me` | `POST /login`, `POST /logout`, `POST /password/olvido`, `POST /password/restablecer` | público |
| Aseguradoras | `GET /aseguradoras` (filtro `q`), `GET /aseguradoras/<id>` | `POST /aseguradoras` | ADMIN |
| Tipos de caso | `GET /tipos-caso`, `GET /tipos-caso/<id>` | `POST /tipos-caso` | ADMIN |
| Licenciados | `GET /licenciados`, `GET /licenciados/<id>` | `POST /licenciados` (crea usuario + licenciado) | ADMIN |
| Expedientes | `GET /expedientes` (filtros `estado`, `tipo_caso_id`, `aseguradora_id`, `juzgado_id`, `licenciado_id`, `q`; paginación `pagina`, `limite`), `GET /expedientes/<id>` | `POST /expedientes` (con su audiencia) | cualquier usuario |
| Agenda | `GET /agenda?fecha=`, `GET /calendario?mes=`, `GET /resumen` | – | – |
| Vistas | `GET /vistas/licenciados`, `/vistas/tipos-caso`, `/vistas/aseguradoras` | – | – |
| Catálogo | `GET /juzgados` | – | – |

**Reglas de acceso.** Un ABOGADO solo ve y crea expedientes propios; un ADMIN ve todo y, al crear un expediente, debe indicar el `licenciado_id`.

**Ejemplo: crear una aseguradora**

```
POST /api/aseguradoras
Authorization: Bearer <token de admin>
{"nombre": "mapfre", "ruc": "0000-9999-0001"}

201 Created
{"aseguradora": {"id": 6, "nombre": "MAPFRE", "ruc": "0000-9999-0001", "activo": 1}}
```

**Ejemplo: consultar expedientes pendientes**

```
GET /api/expedientes?estado=PENDIENTE&limite=2
200 OK
{"total": 102, "pagina": 1, "limite": 2,
 "expedientes": [ {"numero": "...", "cliente": "...", "tipo_caso": "..."}, ... ]}
```

**Errores.** Siempre en JSON con la forma `{"error": {"codigo", "mensaje", "detalles"}}`:

| Código HTTP | Cuándo |
|---|---|
| 400 | Validación (campos faltantes o con formato inválido; el detalle indica cada campo) |
| 401 | Sin sesión, token inválido o vencido |
| 403 | Falta de permisos (rol o expediente ajeno) |
| 404 | El registro no existe |
| 409 | Duplicado (nombre, RUC, usuario, correo, idoneidad, número de expediente) |
| 429 | Demasiados intentos fallidos de login |

# 8. Pruebas

Hay **59 pruebas automáticas** con `pytest` que cubren login y sesión, permisos por rol, crear y consultar en cada módulo, filtros, paginación, validaciones, duplicados, las vistas y el flujo de recuperación de contraseña. Las pruebas se ejecutaron con MariaDB mediante `TEST_MARIADB=1 DB_PASSWORD=<clave> python -m pytest -q`, que usa una base aparte (`parcial2_bd2_test`) y valida el `schema.sql`, las vistas y todas las consultas. **Resultado: 59 pruebas aprobadas.**

# 9. Lecciones aprendidas

1. **Normalizar evita duplicar datos y errores al modificarlos.** Al llevar el diseño hasta la tercera forma normal entendí que cada dato debe vivir en un solo lugar. Por eso separé `licenciados` de `usuarios`: el nombre y el correo se guardan solo en `usuarios` y `licenciados` conserva únicamente los datos profesionales (idoneidad y teléfono). Así, corregir el RUC de una aseguradora o el nombre de un abogado se hace en un único registro y se evitan las anomalías de inserción, actualización y borrado.

2. **Las vistas encapsulan los `JOIN` complejos sin desnormalizar.** Aprendí que una vista le da nombre a una consulta que une varias tablas. La API consulta `v_expedientes_detalle`, que reúne seis tablas, en lugar de repetir ese `JOIN` en cada ruta. De esta forma las tablas se mantienen normalizadas y la lectura sigue siendo sencilla, y si la estructura cambia solo hay que ajustar la vista.

3. **Las consultas parametrizadas y las transacciones son la base de una API segura.** Con PyMySQL usé siempre marcadores `%s` con una tupla de valores, lo que evita la inyección SQL. Además, crear un expediente involucra tres tablas (cliente, expediente y audiencia), por lo que lo hice dentro de una transacción: se confirma con `commit` solo si todo salió bien y se deshace con `rollback` ante cualquier error, de modo que nunca quedan datos a medias.

4. **Separar al usuario del licenciado y controlar los permisos fue la parte más delicada del diseño.** Un abogado inicia sesión (es un usuario) pero además tiene datos profesionales propios, y guardar todo en una sola tabla habría mezclado responsabilidades y duplicado información. Lo resolví con una relación de uno a uno entre `usuarios` y `licenciados` (`usuario_id` único) y con dos roles, ADMIN y ABOGADO. En la API, crear aseguradoras, tipos de caso y licenciados solo lo puede hacer un ADMIN (si no, responde 403), y un abogado únicamente ve y crea sus propios expedientes porque cada consulta filtra por su `licenciado_id`. Aprendí que los permisos se validan en cada endpoint del servidor y no solo en la interfaz.

5. **Mejoraría el sistema completando el CRUD y la consulta de datos.** En este parcial implementé las operaciones de crear y consultar. Como mejora, agregaría la edición y la desactivación de registros (`PUT` y borrado lógico) en todos los módulos, y ampliaría la paginación y los filtros que hoy tiene la lista de expedientes.

# 10. Cómo ejecutarlo y entregables

1. Crear el contenedor de MariaDB (una sola vez; Docker descarga la imagen automáticamente) y abrir la carpeta del proyecto en VS Code:
   `docker run --name bd2t2 -e MARIADB_ROOT_PASSWORD=root123 -p 3308:3306 -v bd2_datos:/var/lib/mysql -d mariadb:11`
2. Ejecutar `DB_PASSWORD=root123 bash iniciar.sh`: crea el entorno virtual, instala dependencias, crea la base y las vistas, carga los datos y arranca el servidor.
3. Abrir http://127.0.0.1:5000. Usuarios de ejemplo: `admin` / `Admin2019!` y `jperez` / `Taller2019!`.

| Entregable | Archivo |
|---|---|
| Script de base de datos | `bd/schema.sql` (tablas y vistas), `bd/datos.py` (datos de ejemplo) |
| Backup de la base de datos | `bd/respaldo_mariadb-dump.sql` (generado con `mariadb-dump`) |
| Código fuente de la API REST | `main.py`, `connections.py`, `db.py`, `config.py`, `routes/` |
| Documentación | `docs/DOCUMENTACION.pdf` (este documento) |
