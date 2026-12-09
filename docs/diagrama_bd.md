# Diagrama de la base de datos (Mermaid)

Versión en imagen: `diagrama_er.png` (generada con Graphviz desde `diagrama_er.dot`).

```mermaid
erDiagram
    usuarios ||--o{ sesiones : "abre"
    usuarios ||--o{ password_resets : "solicita"
    usuarios ||--o| licenciados : "es"
    licenciados ||--o{ expedientes : "lleva"
    aseguradoras ||--o{ expedientes : "cubre"
    tipos_caso ||--o{ expedientes : "clasifica"
    juzgados ||--o{ expedientes : "tramita"
    clientes ||--o{ expedientes : "es parte de"
    expedientes ||--o{ audiencias : "tiene"

    usuarios { int id PK
        varchar nombre_completo
        varchar usuario UK
        varchar correo UK
        varchar password_hash
        enum rol
        tinyint activo }
    sesiones { int id PK
        int usuario_id FK
        char token_hash UK
        datetime expira_en }
    password_resets { int id PK
        int usuario_id FK
        char token UK
        datetime expira_en
        tinyint usado }
    licenciados { int id PK
        int usuario_id FK
        varchar idoneidad UK
        varchar telefono
        tinyint activo }
    aseguradoras { int id PK
        varchar nombre UK
        varchar ruc UK
        tinyint activo }
    tipos_caso { int id PK
        varchar nombre UK
        varchar descripcion
        tinyint activo }
    juzgados { int id PK
        varchar nombre UK
        varchar ubicacion
        tinyint activo }
    clientes { int id PK
        varchar nombre
        varchar cedula UK }
    expedientes { int id PK
        varchar numero UK
        int aseguradora_id FK
        int tipo_caso_id FK
        int juzgado_id FK
        int cliente_id FK
        int licenciado_id FK
        enum estado
        date fecha_apertura
        date fecha_cierre }
    audiencias { int id PK
        int expediente_id FK
        datetime fecha_hora
        varchar descripcion }
```

Vistas: `v_agenda_dia`, `v_expedientes_detalle`, `v_resumen_licenciado`, `v_resumen_tipo_caso`, `v_resumen_aseguradora`.
La normalización (1FN, 2FN, 3FN) y las decisiones de diseño están en `DOCUMENTACION.md` / `DOCUMENTACION.pdf`.
