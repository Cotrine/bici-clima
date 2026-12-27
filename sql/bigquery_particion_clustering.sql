-- Módulo 3: partición y clustering en BigQuery (dataset bici_clima_dw)
-- Resultados medidos con viajes_jc (Jersey City, feb 2026, 25,809 viajes)

-- 1) Tabla particionada por día (la crea el flujo de Kestra 06_jc_gcp)
--    Todo el mes:            403 KB procesados
--    Un solo día (filtro):    17 KB procesados  (-96%)
SELECT COUNT(*), AVG(TIMESTAMP_DIFF(ended_at, started_at, MINUTE))
FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc`
WHERE DATE(started_at) = '2026-02-10';

-- 2) Misma tabla + clustering por tipo de usuario
CREATE OR REPLACE TABLE `dtc-de-course-516818.bici_clima_dw.viajes_jc_clustered`
PARTITION BY DATE(started_at)
CLUSTER BY member_casual AS
SELECT * FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc`;

--    WHERE member_casual = 'casual': estimado igual en las dos (201.63 KB);
--    real 201.63 KB (solo partición) vs 192.78 KB (con clustering).
SELECT COUNT(*)
FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc_clustered`
WHERE member_casual = 'casual';

-- 3) Ver las particiones reales (la ficha de la consola se actualiza con retraso)
SELECT table_name, partition_id, total_rows
FROM `dtc-de-course-516818.bici_clima_dw.INFORMATION_SCHEMA.PARTITIONS`
WHERE table_name = 'viajes_jc_clustered'
ORDER BY partition_id;
