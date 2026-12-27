{{ config(materialized='table') }}

with viajes_hora as (
    select
        fecha_hora,
        count(*)                            as viajes,
        countif(tipo_usuario = 'casual')    as viajes_casual,
        round(avg(duracion_min), 1)         as duracion_promedio_min
    from {{ ref('stg_viajes') }}
    group by fecha_hora
)

select
    c.fecha_hora,
    c.temp_c,
    c.lluvia_mm,
    c.nieve_cm,
    c.hubo_precipitacion,
    case
        when c.hubo_precipitacion then 'Lluvia o nieve'
        when c.temp_c < 0         then 'Seco bajo cero (<0 C)'
        else                           'Seco (>=0 C)'
    end                                     as categoria_clima,
    coalesce(v.viajes, 0)                   as viajes,
    coalesce(v.viajes_casual, 0)            as viajes_casual,
    v.duracion_promedio_min
from {{ ref('stg_clima') }} c
left join viajes_hora v
    on v.fecha_hora = c.fecha_hora
