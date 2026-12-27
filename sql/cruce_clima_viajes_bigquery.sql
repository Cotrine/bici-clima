-- ¿El clima cambia cómo se usan las bicis? Versión BigQuery (Jersey City, feb 2026)
-- viajes_jc (Kestra 06_jc_gcp) × clima (Kestra 09_clima_gcp, Open-Meteo, hora local NY)
--
-- Diferencias con la versión Postgres (cruce_clima_viajes.sql):
--   DATE_TRUNC('hour', x)          → DATETIME_TRUNC(DATETIME(x), HOUR)  (TIMESTAMP → DATETIME, como fecha_hora)
--   COUNT(*) FILTER (WHERE ...)    → COUNTIF(...)
--   x::numeric                     → no hace falta
--   tablas con dirección completa  → `proyecto.dataset.tabla`
--
-- Resultado (424 KB procesados):
--   Seco (>=0 C)           196 h  12,066 viajes  62 viajes/h          15.1% casual
--   Seco bajo cero (<0 C)  366 h  12,155 viajes  33 viajes/h  (-47%)  12.7% casual
--   Lluvia o nieve          59 h   1,582 viajes  27 viajes/h  (-56%)  12.1% casual
-- Nota: el JOIN solo cuenta horas con al menos un viaje (621 de 672).

WITH clima_cat AS (
    SELECT
        fecha_hora,
        CASE
            WHEN lluvia_mm > 0 OR nieve_cm > 0 THEN 'Lluvia o nieve'
            WHEN temp_c < 0                    THEN 'Seco bajo cero (<0 C)'
            ELSE                                    'Seco (>=0 C)'
        END AS clima
    FROM `dtc-de-course-516818.bici_clima_dw.clima`
),
viajes_hora AS (
    SELECT
        DATETIME_TRUNC(DATETIME(started_at), HOUR)  AS fecha_hora,
        COUNT(*)                                    AS viajes,
        COUNTIF(member_casual = 'casual')           AS casuales
    FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc`
    GROUP BY 1
)
SELECT
    c.clima,
    COUNT(*)                                           AS horas,
    SUM(v.viajes)                                      AS viajes,
    ROUND(SUM(v.viajes) / COUNT(*))                    AS viajes_por_hora,
    ROUND(100.0 * SUM(v.casuales) / SUM(v.viajes), 1)  AS pct_casual
FROM clima_cat c
JOIN viajes_hora v ON v.fecha_hora = c.fecha_hora
GROUP BY c.clima
ORDER BY viajes_por_hora DESC;
