select
    -- identificador (la clave primaria: una fila por hora)
    fecha_hora,

    -- medidas del clima
    cast(temp_c    as float64) as temp_c,
    cast(lluvia_mm as float64) as lluvia_mm,
    cast(nieve_cm  as float64) as nieve_cm,

    -- columna derivada: ¿llovió o nevó en esa hora?
    (lluvia_mm > 0 or nieve_cm > 0) as hubo_precipitacion

from {{ source('crudo', 'clima') }}
