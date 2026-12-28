# Bici-Clima: ¿El clima cambia cómo se usan las bicis en Nueva York?

![Python](https://img.shields.io/badge/Python-3776AB?style=flat-square&logo=python&logoColor=white) ![SQL](https://img.shields.io/badge/SQL-4479A1?style=flat-square&logo=postgresql&logoColor=white) ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=flat-square&logo=postgresql&logoColor=white) ![Docker](https://img.shields.io/badge/Docker-2496ED?style=flat-square&logo=docker&logoColor=white) ![Kestra](https://img.shields.io/badge/Kestra-6047EC?style=flat-square&logo=kestra&logoColor=white) ![Terraform](https://img.shields.io/badge/Terraform-844FBA?style=flat-square&logo=terraform&logoColor=white) ![Google Cloud](https://img.shields.io/badge/Google_Cloud-4285F4?style=flat-square&logo=googlecloud&logoColor=white) ![BigQuery](https://img.shields.io/badge/BigQuery-669DF6?style=flat-square&logo=googlebigquery&logoColor=white) ![dbt](https://img.shields.io/badge/dbt-FF694B?style=flat-square&logo=dbt&logoColor=white)

Pipeline de datos **end-to-end** que cruza los viajes de **Citi Bike** (el sistema de bicicletas públicas de NYC) con el **clima por hora** de Open-Meteo. Cubre la ingesta local en Docker, la orquestación con Kestra, el Data Lake / Data Warehouse en Google Cloud con la infraestructura definida en Terraform, y las transformaciones con dbt.

Proyecto propio construido mientras seguía el [Data Engineering Zoomcamp](https://github.com/DataTalksClub/data-engineering-zoomcamp) de DataTalksClub, con datos distintos a los del curso.

## Resultado

**[Ver el dashboard interactivo en Looker Studio](https://datastudio.google.com/reporting/7c4d1a8d-bd62-4a92-bdeb-e491ce67a265)**: KPIs, viajes por día junto a la lluvia y nieve, el patrón por hora del día y el efecto en usuarios casuales (Jersey City, febrero 2026). Se puede filtrar por fecha y por clima.

También lo hice en **Power BI**, con medidas DAX (`CALCULATE`, `DIVIDE`). Ahí apareció un hallazgo nuevo: la lluvia frena más el uso en fin de semana (−76%) que en días laborables (−62%), aunque hubo pocas horas de lluvia en fin de semana.

![Dashboard de Power BI: viajes por hora según el clima, viajes y lluvia por día, patrón por hora del día y efecto en usuarios casuales](docs/img/dashboard_powerbi.png)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/resultado_clima_dark.svg">
  <img alt="Viajes por hora según el clima, con el clima seco como 100. Nueva York: bajo cero 51, lluvia o nieve 38. Jersey City: bajo cero 52, lluvia o nieve 33." src="docs/img/resultado_clima_light.svg">
</picture>

Febrero 2026, **1,219,444 viajes** cruzados con **672 horas** de clima:

| Clima en la hora | Horas | Viajes | Viajes por hora | % usuarios casuales |
|---|---:|---:|---:|---:|
| Seco (≥ 0 °C) | 188 | 558,395 | **2,970** | 10.5% |
| Seco bajo cero (< 0 °C) | 391 | 591,365 | **1,512** (−49%) | 7.5% |
| Lluvia o nieve | 61 | 69,513 | **1,140** (−62%) | 7.7% |

**Respuesta: sí.** Con lluvia o nieve, el uso por hora cae a menos de la mitad, y los usuarios ocasionales (`casual`) dejan de usar las bicis más que los miembros. Comparar por **viajes por hora**, y no por el total bruto, fue clave: hubo muchas más horas bajo cero que horas secas.

**Validado en una segunda ciudad y en otro motor:** el mismo análisis en **BigQuery**, con los viajes de **Jersey City** (25,809) y el clima cargado por Kestra, da el mismo patrón:

| Caída de viajes por hora vs seco | NYC (PostgreSQL) | Jersey City (BigQuery) |
|---|---:|---:|
| Seco bajo cero | −49% | −47% |
| Lluvia o nieve | −62% | −56% (−67% contando las horas sin viajes, ver sección 7) |
| % casual: seco → lluvia o nieve | 10.5% → 7.7% | 15.1% → 12.1% |

Consultas: [`sql/cruce_clima_viajes.sql`](sql/cruce_clima_viajes.sql) (Postgres) · [`sql/cruce_clima_viajes_bigquery.sql`](sql/cruce_clima_viajes_bigquery.sql) (BigQuery).

## Arquitectura

```mermaid
flowchart LR
    S3[(Citi Bike<br/>S3 · CSV en ZIP)] --> ING
    API[(Open-Meteo API<br/>JSON por hora)] --> ING
    subgraph Local["Docker Compose (local)"]
        ING[ingest_data.py<br/>pandas + click] --> PG[(PostgreSQL)]
        PGA[pgAdmin] --- PG
        K[Kestra<br/>orquestador]
    end
    K -->|staging + MERGE| PG
    K -->|upload| GCS[(Cloud Storage<br/>Data Lake)]
    GCS -->|tabla externa| BQ[(BigQuery<br/>Data Warehouse)]
    TF[Terraform] -.crea.-> GCS
    TF -.crea.-> BQ
```

## Stack

| Capa | Herramientas |
|---|---|
| Lenguajes | Python 3.13 (pandas, SQLAlchemy, click, tqdm), SQL |
| Entorno | uv (dependencias con lockfile), Docker, Docker Compose |
| Base de datos local | PostgreSQL 18, pgAdmin |
| Orquestación | Kestra 1.1 |
| Nube | GCP: Cloud Storage, BigQuery |
| Infraestructura como código | Terraform |
| Transformación | dbt Core (adaptador BigQuery) |
| Machine Learning | BigQuery ML (regresión lineal), TensorFlow Serving |
| Visualización | Looker Studio y Power BI (DAX), conectados a BigQuery |

## Qué hace cada parte

**1. Ingesta por lotes (`pipeline/ingest_data.py`)**
- CLI con `click`: el mes se valida con `IntRange(1, 12)` y la conexión se puede configurar.
- Descarga el ZIP mensual a un directorio temporal y lee **todos los CSV** que trae (algunos meses vienen en varias partes). Descarta los archivos `__MACOSX`.
- Carga **por chunks** de 100,000 filas para no llenar la memoria, con **tipos fijados** (`dtype` + `parse_dates`). Así cada chunk llega con los mismos tipos a Postgres.
- Se empaqueta en una imagen Docker (`pipeline/Dockerfile`) con `uv sync --locked --no-dev`.

**2. Clima (Open-Meteo)**
- API de archivo histórico con `timezone=America/New_York`, para que las horas coincidan con los timestamps locales de Citi Bike.
- Cruce en SQL por hora: `DATE_TRUNC('hour', started_at) = fecha_hora` ([`sql/cruce_clima_viajes.sql`](sql/cruce_clima_viajes.sql)).

**3. Orquestación (Kestra, `flows/`)**
- **ETL idempotente:** staging + `MERGE ... WHEN NOT MATCHED`. Re-ejecutar no duplica filas (probado dos veces: 25,809 filas).
- **Programación y backfill** mensual, con `concurrency: limit: 1` para que dos meses no pisen la misma tabla de staging.
- **ELT a GCP:** CSV → Cloud Storage → tabla externa en BigQuery → `MERGE` a una tabla **particionada por día** (`DATE(started_at)`).
- **Clima a BigQuery (`09_clima_gcp`):** Open-Meteo (JSON) → CSV → Cloud Storage → tabla externa → `MERGE ON fecha_hora` a la tabla `clima` (672 horas, `DATETIME` en hora local de NY, sin partición porque pesa muy poco).
- Las credenciales de GCP y las API keys están en el **KV Store** de Kestra, nunca en el repositorio.

**4. Infraestructura (`terraform/`)**
- Bucket de Cloud Storage (Data Lake) y dataset de BigQuery (Data Warehouse), creados con una cuenta de servicio de permisos mínimos.

**5. Optimización en BigQuery** ([`sql/bigquery_particion_clustering.sql`](sql/bigquery_particion_clustering.sql))
- **Partición por día:** una consulta filtrada por fecha lee **17 KB en vez de 403 KB (~96% menos datos procesados)**. En BigQuery, menos datos leídos significa menor costo.
- **Clustering** por `member_casual`: los bytes reales bajan aunque el estimado no lo muestre (201.6 → 192.8 KB). Con tablas de menos de 1 GB el efecto es pequeño.

**6. Machine Learning en BigQuery y despliegue** ([`ml/`](ml/))
- Regresión lineal múltiple con **BigQuery ML**, solo en SQL, para predecir la duración de un viaje. Features: tipo de bici, tipo de usuario, estación, hora y día (como categorías, con one-hot automático) y distancia geográfica (`ST_DISTANCE`).
- Evaluación: **MAE 3.35 min**, R² 0.19. La correlación distancia–duración es solo 0.33, porque muchos viajes son paseos.
- El modelo se exportó a Cloud Storage (`EXPORT MODEL`) y se sirvió como **API REST con TensorFlow Serving en Docker** ([`ml/servir_modelo.sh`](ml/servir_modelo.sh)). Ejemplo: para un viaje de 2 km a las 8 a.m. predice **21.5 min** para un miembro y **23.9 min** para un usuario casual.

**7. Transformaciones con dbt** ([`bici_dbt/`](bici_dbt/))
- Las tablas crudas de BigQuery se declaran como *sources*, y cada transformación es un archivo `.sql` con un `SELECT`. `dbt run` crea todo en BigQuery en el orden correcto.
- Capas: `stg_viajes` y `stg_clima` (vistas, limpieza y nombres claros) → `fct_viajes_por_hora` (tabla, una fila por hora con su clima y sus viajes).
- La tabla final parte del clima con un `LEFT JOIN`, así que las horas sin viajes cuentan como 0. Con eso, la caída por lluvia o nieve en Jersey City pasa de −56% a **−67%**: 22 de las 51 horas sin viajes eran horas con precipitación, y el `JOIN` simple las dejaba fuera.

## Cómo ejecutarlo

Requisitos: Docker, [uv](https://docs.astral.sh/uv/) y, para la parte de nube, una cuenta de GCP con Terraform.

```bash
# 1. Levantar Postgres, pgAdmin y Kestra
cd pipeline
docker volume create bici_postgres_data
docker volume create bici_pgadmin_data
docker compose up -d
#   pgAdmin → http://localhost:8085   ·   Kestra → http://localhost:8080

# 2. Cargar un mes de viajes (local)
uv sync
uv run python ingest_data.py --year 2026 --month 2

# 3. Infraestructura en GCP
cd ../terraform
terraform init && terraform plan && terraform apply
```

> Nota: las contraseñas de `docker-compose.yaml` (`root`, etc.) son **solo para desarrollo local**. La llave de servicio de GCP se guarda fuera del repositorio, y `GEMINI_API_KEY` se lee de una variable de entorno.

## Estructura

```
bici-clima/
├── pipeline/
│   ├── ingest_data.py        # ingesta CLI (click + pandas + SQLAlchemy)
│   ├── Dockerfile            # imagen de la ingesta con uv
│   ├── docker-compose.yaml   # Postgres + pgAdmin + Kestra
│   ├── explorar_bicis.ipynb  # exploración de datos y API de clima
│   └── pyproject.toml / uv.lock
├── flows/                    # flujos de Kestra (YAML)
├── sql/
│   ├── cruce_clima_viajes.sql             # el análisis que responde la pregunta (Postgres)
│   ├── cruce_clima_viajes_bigquery.sql    # el mismo análisis en BigQuery (Jersey City)
│   └── bigquery_particion_clustering.sql  # partición, clustering y costos
├── bici_dbt/                 # proyecto dbt: sources, staging y marts
├── docs/img/                 # gráfico del resultado (versión clara y oscura)
├── ml/
│   ├── duracion_model.sql    # BigQuery ML: features, entrenamiento, evaluación, export
│   └── servir_modelo.sh      # TensorFlow Serving en Docker + ejemplo con curl
└── terraform/                # GCS + BigQuery
```

## Próximos pasos
- Agregar el clima como feature del modelo de duración.
- Tests de calidad de datos con dbt.
- Renombrar `lluvia_mm` a `precipitacion_mm`: Open-Meteo entrega la precipitación total, que incluye la nieve derretida.

## Datos
- Viajes: [Citi Bike System Data](https://citibikenyc.com/system-data)
- Clima: [Open-Meteo Historical Weather API](https://open-meteo.com/en/docs/historical-weather-api)
