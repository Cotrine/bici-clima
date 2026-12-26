-- ¿El clima cambia cómo se usan las bicis en Nueva York?
-- Cruza cada viaje (viajes) con el clima de su hora (clima, Open-Meteo, hora local NY)
-- y compara viajes POR HORA, no totales (hubo muchas más horas bajo cero que secas).

WITH clima_cat AS (
    SELECT
        fecha_hora,
        CASE
            WHEN lluvia_mm > 0 OR nieve_cm > 0 THEN 'Lluvia o nieve'
            WHEN temp_c < 0                    THEN 'Seco bajo cero (<0 C)'
            ELSE                                    'Seco (>=0 C)'
        END AS clima
    FROM clima
),
viajes_hora AS (
    SELECT
        DATE_TRUNC('hour', started_at)        AS fecha_hora,
        COUNT(*)                              AS viajes,
        COUNT(*) FILTER (WHERE member_casual = 'casual') AS casuales
    FROM viajes
    GROUP BY 1
)
SELECT
    c.clima,
    COUNT(*)                                              AS horas,
    SUM(v.viajes)                                         AS viajes,
    ROUND(SUM(v.viajes)::numeric / COUNT(*))              AS viajes_por_hora,
    ROUND(100.0 * SUM(v.casuales) / SUM(v.viajes), 1)     AS pct_casual
FROM clima_cat c
JOIN viajes_hora v ON v.fecha_hora = c.fecha_hora
GROUP BY c.clima
ORDER BY viajes_por_hora DESC;
