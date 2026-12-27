select
    -- identificadores
    ride_id                              as viaje_id,
    start_station_id                     as estacion_inicio_id,
    end_station_id                       as estacion_fin_id,

    -- tiempos
    started_at                           as inicio,
    ended_at                             as fin,
    datetime_trunc(datetime(started_at), hour) as fecha_hora,

    -- detalles del viaje
    rideable_type                        as tipo_bici,
    member_casual                        as tipo_usuario,
    timestamp_diff(ended_at, started_at, second) / 60 as duracion_min,

    -- ubicación
    start_lat, start_lng, end_lat, end_lng

from {{ source('crudo', 'viajes_jc') }}
