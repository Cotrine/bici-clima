-- BigQuery ML: predecir la duración de un viaje (minutos) con regresión lineal múltiple

-- 1) Tabla de features (25,302 viajes tras los filtros)
--    hora y día de la semana como STRING = categorías (one-hot automático)
CREATE OR REPLACE TABLE `dtc-de-course-516818.bici_clima_dw.viajes_jc_ml` AS
SELECT
  rideable_type,
  member_casual,
  start_station_id,
  CAST(EXTRACT(HOUR FROM started_at) AS STRING)       AS hora,
  CAST(EXTRACT(DAYOFWEEK FROM started_at) AS STRING)  AS dia_semana,
  ST_DISTANCE(ST_GEOGPOINT(start_lng, start_lat),
              ST_GEOGPOINT(end_lng, end_lat))         AS distancia_m,
  TIMESTAMP_DIFF(ended_at, started_at, SECOND) / 60   AS duracion_min
FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc`
WHERE end_lat IS NOT NULL                                            -- sin destino
  AND TIMESTAMP_DIFF(ended_at, started_at, MINUTE) BETWEEN 1 AND 120; -- viajes anómalos

-- 2) Entrenar
CREATE OR REPLACE MODEL `dtc-de-course-516818.bici_clima_dw.duracion_model`
OPTIONS (
  model_type = 'linear_reg',
  input_label_cols = ['duracion_min'],
  data_split_method = 'AUTO_SPLIT'
) AS
SELECT * FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc_ml`;

-- 3) Evaluar  →  MAE 3.35 min · mediana del error 2.07 · R² 0.19
SELECT * FROM ML.EVALUATE(MODEL `dtc-de-course-516818.bici_clima_dw.duracion_model`);

-- 4) Explicar predicciones (top 3 features)
SELECT *
FROM ML.EXPLAIN_PREDICT(
  MODEL `dtc-de-course-516818.bici_clima_dw.duracion_model`,
  (SELECT * FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc_ml` LIMIT 10),
  STRUCT(3 AS top_k_features)
);

-- 5) Verificación estadística: Pearson distancia-duración = 0.33 (R² simple ≈ 0.11)
SELECT CORR(distancia_m, duracion_min) AS pearson
FROM `dtc-de-course-516818.bici_clima_dw.viajes_jc_ml`;

-- 6) Exportar el modelo (formato TensorFlow SavedModel) al Data Lake
EXPORT MODEL `dtc-de-course-516818.bici_clima_dw.duracion_model`
OPTIONS (URI = 'gs://bici-clima-lake-dtc-de-course-516818/modelos/duracion_model');
