#!/usr/bin/env bash
# Sirve duracion_model (exportado desde BigQuery ML) como API REST con TensorFlow Serving.
# Requisitos: gcloud con sesión iniciada (gcloud auth login) y Docker.
set -euo pipefail

BUCKET="gs://bici-clima-lake-dtc-de-course-516818/modelos/duracion_model"
SERVING_DIR="$HOME/serving_dir/duracion_model"

# 1) Descargar el modelo y dejarlo en la estructura que pide TF Serving: <modelo>/<versión>/
mkdir -p "$HOME/bici_modelo" "$SERVING_DIR/1"
gcloud storage cp -r "$BUCKET" "$HOME/bici_modelo/"
cp -r "$HOME/bici_modelo/duracion_model/"* "$SERVING_DIR/1/"

# 2) Levantar el servidor (Ctrl+C para apagarlo)
docker run --rm -p 8501:8501 \
  -v "$SERVING_DIR":/models/duracion_model \
  -e MODEL_NAME=duracion_model \
  tensorflow/serving

# 3) En otra terminal, pedir una predicción:
# curl -X POST http://localhost:8501/v1/models/duracion_model:predict \
#   -d '{"instances": [{"rideable_type":"classic_bike", "member_casual":"member",
#        "start_station_id":"JC008", "hora":"8", "dia_semana":"3", "distancia_m":2000.0}]}'
#   → {"predictions": [[21.5]]}   (con "casual": 23.9)
