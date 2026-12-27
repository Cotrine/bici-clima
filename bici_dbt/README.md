# bici_dbt: transformaciones con dbt

Este proyecto de dbt toma las tablas crudas que Kestra cargó en BigQuery y las convierte en una tabla final, lista para analizar o para un dashboard: **cuántos viajes hubo en cada hora y qué clima hacía**.

## Qué es dbt, en pocas palabras

Cada tabla es un archivo `.sql` que solo tiene un `SELECT`. Al ejecutar `dbt run`, dbt:

1. agrega el `CREATE TABLE` o `CREATE VIEW` que falta;
2. manda el SQL a BigQuery, que es quien lo ejecuta (los datos nunca bajan a la computadora);
3. respeta el orden: si una tabla usa otra, crea primero la que se necesita.

La ventaja frente a escribir las consultas a mano en la consola: todo queda guardado en git, se puede reconstruir con un solo comando y se ve claramente de dónde sale cada tabla.

## Flujo de los datos

```mermaid
flowchart LR
    V[(bici_clima_dw.viajes_jc<br/>crudo)] --> SV[stg_viajes<br/>vista]
    C[(bici_clima_dw.clima<br/>crudo)] --> SC[stg_clima<br/>vista]
    SV --> F[fct_viajes_por_hora<br/>tabla]
    SC --> F
```

| Capa | Modelo | Qué hace |
|---|---|---|
| Fuentes | `models/staging/sources.yml` | dice dónde están las tablas crudas, para usarlas con `source('crudo', ...)` |
| Staging | `stg_viajes` | renombra columnas, calcula la duración en minutos y la hora del viaje (`fecha_hora`), que sirve para unirlo con el clima |
| Staging | `stg_clima` | fija los tipos y agrega `hubo_precipitacion` (si llovió o nevó en esa hora) |
| Marts | `fct_viajes_por_hora` | una fila por hora (672 en febrero 2026): clima, categoría de clima, viajes, viajes casuales y duración promedio |

La tabla final parte del **clima** y le une los viajes con un `LEFT JOIN`. Así no se pierden las horas en que no hubo ningún viaje, y cuentan como 0.

## Lo que mostró

Al incluir las horas sin viajes, el efecto de la lluvia en Jersey City resultó mayor de lo que mostraba el cruce con `JOIN` simple:

| Clima | Horas | Viajes por hora | Caída vs seco |
|---|---:|---:|---:|
| Seco (>= 0 C) | 202 | 60 | |
| Seco bajo cero | 389 | 31 | -48% |
| Lluvia o nieve | 81 | 20 | -67% |

De las 51 horas sin viajes, 22 eran horas con lluvia o nieve. El `JOIN` simple las dejaba fuera.

## Cómo ejecutarlo

Requisitos: dbt Core con el adaptador de BigQuery y una cuenta de servicio de GCP.

```bash
uv tool install dbt-core --with dbt-bigquery --python 3.12
```

La conexión va en `~/.dbt/profiles.yml`, fuera del repositorio, para que la ruta de la llave no se suba:

```yaml
bici_dbt:
  target: dev
  outputs:
    dev:
      type: bigquery
      method: service-account
      keyfile: /ruta/a/tu-llave.json
      project: tu-proyecto-gcp
      dataset: dbt_bici
      location: US
      threads: 4
```

```bash
cd bici_dbt
dbt debug    # prueba la conexión
dbt run      # crea las vistas y la tabla en el dataset dbt_bici
```
