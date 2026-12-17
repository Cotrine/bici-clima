from pathlib import Path
import tempfile
import urllib.request
import zipfile

import click
import pandas as pd
from sqlalchemy import create_engine
from tqdm.auto import tqdm

dtype = {
    "ride_id": "string",
    "rideable_type": "string",
    "start_station_name": "string",
    "start_station_id": "string",
    "end_station_name": "string",
    "end_station_id": "string",
    "start_lat": "float64",
    "start_lng": "float64",
    "end_lat": "float64",
    "end_lng": "float64",
    "member_casual": "string",
}
parse_dates = ["started_at", "ended_at"]


@click.command()
@click.option("--pg-user", default="root", help="Usuario de Postgres")
@click.option("--pg-pass", default="root", help="Clave de Postgres")
@click.option("--pg-host", default="localhost", help="Host de Postgres")
@click.option("--pg-port", default=5432, type=int, help="Puerto de Postgres")
@click.option("--pg-db", default="bici", help="Base de datos")
@click.option("--year", default=2026, type=int, help="Año del archivo")
@click.option("--month", default=2, type=click.IntRange(1, 12), help="Mes (1-12)")
@click.option("--target-table", default="viajes", help="Tabla destino")
@click.option("--chunksize", default=100000, type=int, help="Filas por chunk")
def run(pg_user, pg_pass, pg_host, pg_port, pg_db, year, month, target_table, chunksize):
    url = f"https://s3.amazonaws.com/tripdata/{year}{month:02d}-citibike-tripdata.zip"
    engine = create_engine(f"postgresql+psycopg://{pg_user}:{pg_pass}@{pg_host}:{pg_port}/{pg_db}")

    with tempfile.TemporaryDirectory() as tmpdir:
        zip_path = Path(tmpdir) / "tripdata.zip"
        print("Descargando:", url)
        urllib.request.urlretrieve(url, zip_path)

        with zipfile.ZipFile(zip_path) as z:
            csv_names = sorted(
                n for n in z.namelist()
                if n.endswith(".csv") and not n.startswith("__MACOSX")
            )
            first = True
            for csv_name in csv_names:
                df_iter = pd.read_csv(
                    z.open(csv_name),
                    dtype=dtype,
                    parse_dates=parse_dates,
                    iterator=True,
                    chunksize=chunksize,
                )
                for df_chunk in tqdm(df_iter, desc=csv_name):
                    if first:
                        df_chunk.head(0).to_sql(name=target_table, con=engine, if_exists="replace", index=False)
                        first = False
                    df_chunk.to_sql(name=target_table, con=engine, if_exists="append", index=False)


if __name__ == "__main__":
    run()