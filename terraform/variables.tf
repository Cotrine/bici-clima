variable "credentials" {
      description = "Ruta a la llave JSON de GCP"
      default     = "../../claves_gcp/bici-creds.json"
    }

    variable "project" {
      description = "ID de proyecto en GCP"
      default     = "dtc-de-course-516818"
    }

    variable "region" {
      description = "Region de GCP"
      default     = "us-central1"
    }

    variable "location" {
      description = "Ubicacion de bucket y dataset"
      default     = "US"
    }

    variable "bq_dataset_name" {
      description = "Nombre del dataset en BigQuery"
      default     = "bici_clima_dw"
    }

    variable "gcs_bucket_name" {
      description = "Nombre unico global del bucket en GCS"
      default     = "bici-clima-lake-dtc-de-course-516818"
    }