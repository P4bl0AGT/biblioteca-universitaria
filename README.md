# Biblioteca universitaria

Proyecto académico grupal de **Taller de Base de Datos, PUCV**, desarrollado por **Pablo Aguilera Tapia**, **Benjamín Gómez Beltrán** y **Joaquín Garrido Riquelme**. El proyecto modela en PostgreSQL el catálogo de una biblioteca, la circulación de ejemplares y el seguimiento de multas.

| Área | Funcionalidad |
| --- | --- |
| Catálogo | Libros, autores, categorías, editoriales y ejemplares. |
| Circulación | Usuarios, préstamos, devoluciones y reservas. Un índice único parcial impide dos préstamos abiertos para el mismo ejemplar. |
| Cobranza y auditoría | Registro y pago de multas, validación de préstamos y multas, y trazabilidad de los cambios. |
| Consultas y acceso | Vistas de circulación y deuda, consultas de ejemplo y perfiles opcionales de acceso. |

## Ejecutar en local

Usa PostgreSQL y los comandos `createdb` y `psql`. Se verificó el SQL en PostgreSQL 18.4 sobre una base vacía, incluidos los tres talleres de ejemplo y el acceso de lectura del perfil de reportes. Desde la raíz del repositorio, ejecuta la instalación y la prueba en una base nueva.

```sh
createdb biblioteca_demo
psql -X -d biblioteca_demo -f instalar.sql
psql -X -d biblioteca_demo -f pruebas/verificar.sql
```

La instalación carga el esquema y los datos de demostración en una transacción. La prueba crea un lector y un ejemplar temporales, comprueba el préstamo, los rechazos esperados, el pago, la devolución, las vistas y la auditoría, y revierte los cambios al terminar.

Las consultas de los talleres 3 y 4 se pueden ejecutar por separado. El ejemplo del taller 5 incorpora sus propios casos de prueba y revierte sus operaciones sobre los datos.

```sh
psql -X -v ON_ERROR_STOP=1 -d biblioteca_demo -f ejemplos/taller_03_consultas.sql
psql -X -v ON_ERROR_STOP=1 -d biblioteca_demo -f ejemplos/taller_04_consultas.sql
psql -X -d biblioteca_demo -f ejemplos/taller_05_administracion.sql
```

### Perfiles de acceso opcionales

Para revisar los perfiles del taller 6, ejecuta `sql/07_roles.sql` como propietario de la base de demostración y con permisos para administrar roles. El script revoca el acceso general de `PUBLIC` a esa base y asigna los permisos de catálogo, circulación, cobranza, reportes y administración. Los perfiles son roles de grupo sin inicio de sesión.

```sh
psql -X -d biblioteca_demo -f sql/07_roles.sql
```

### Respaldo y restauración

Para probar un respaldo en la misma instalación de PostgreSQL, restaura sobre otra base vacía y vuelve a ejecutar la prueba funcional.

```sh
pg_dump -Fc -f biblioteca_demo.dump biblioteca_demo
createdb biblioteca_restaurada
pg_restore --exit-on-error -d biblioteca_restaurada biblioteca_demo.dump
psql -X -d biblioteca_restaurada -f pruebas/verificar.sql
```

## Origen de los scripts

- El esquema, la carga base y los ejemplos de los talleres 3 a 5 proceden de los SQL originales del equipo. La carga conserva las relaciones del conjunto original y reemplaza los identificadores, nombres y correos de los lectores por valores ficticios.
- Las 12 funciones PL/pgSQL y la matriz de permisos se reconstruyeron a partir del anexo E del informe. La auditoría, los cuatro triggers y las dos vistas se recuperaron del anexo F.
- La instalación integra por separado los tres cambios de esquema del taller 5. Las cuentas y contraseñas de laboratorio se reemplazaron por roles de grupo sin credenciales en el script opcional.

