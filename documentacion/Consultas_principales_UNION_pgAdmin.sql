-- Abrir Query Tool en pgAdmin y seleccionar la base bancosangre de localhost.
-- Seleccionar una consulta completa y pulsar F5.
-- Ejecutar las tres por separado para revisar cada resultado en Data Output.

-- Consultas multitabla ejecutadas por los tres botones principales del dashboard.
-- Solo lectura: base bancosangre, localhost.
-- UNION combina identificadores y elimina duplicados entre ambas condiciones.
-- Inventario: incidencias de conservación o vencimiento.
-- Solicitudes: pendientes/compatibles o urgentes/emergencias, sin despacho.
-- Donantes: diferidos o con algún tamizaje reactivo registrado.
-- Los indicadores son informativos; no autorizan donaciones ni despachos.

-- inventario
WITH existencias AS (
    SELECT h.*, c.temp_min, c.temp_max, c.ultima_temperatura
      FROM hemocomponentes h
      INNER JOIN unidades_sangre u ON u.id = h.unidad_matriz_id
      LEFT JOIN camaras_refrigeracion c ON c.id = h.camara_id
), componentes_revisar AS (
    SELECT id FROM existencias
     WHERE estado NOT IN ('despachado','incinerado','fraccionado')
       AND (camara_id IS NULL OR ultima_temperatura IS NULL
           OR ultima_temperatura NOT BETWEEN temp_min AND temp_max)
    UNION
    SELECT id FROM existencias
     WHERE estado <> 'incinerado' AND fecha_vencimiento < current_date
)
SELECT count(*) FILTER (WHERE estado = 'disponible' AND fecha_vencimiento >= current_date) AS disponibles,
       count(*) FILTER (WHERE estado = 'disponible' AND fecha_vencimiento BETWEEN current_date AND current_date + 3) AS proximas,
       count(*) FILTER (WHERE estado = 'cuarentena') AS cuarentena,
       count(*) FILTER (WHERE estado NOT IN ('despachado','incinerado','fraccionado')
           AND (camara_id IS NULL OR ultima_temperatura IS NULL
               OR ultima_temperatura NOT BETWEEN temp_min AND temp_max)) AS conservacion_revisar,
       count(*) FILTER (WHERE estado <> 'incinerado' AND fecha_vencimiento < current_date) AS vencimiento_revisar,
       coalesce(round(avg(volumen_ml) FILTER (WHERE estado = 'disponible'), 2), 0) AS volumen_promedio_ml,
       (SELECT count(*) FROM componentes_revisar) AS componentes_con_incidencias
  FROM existencias;

-- solicitudes
WITH pedidos AS (
    SELECT s.*, p.dni, EXISTS (
        SELECT 1 FROM detalle_despachos d WHERE d.solicitud_id = s.id) AS despachada,
        EXISTS (SELECT 1 FROM detalle_pruebas_cruzadas pc
            WHERE pc.solicitud_id = s.id AND pc.compatible) AS prueba_compatible
      FROM solicitudes_transfusionales s INNER JOIN pacientes p ON p.id = s.paciente_id
), pedidos_priorizados AS (
    SELECT id FROM pedidos
     WHERE estado IN ('pendiente','compatible') AND NOT despachada
    UNION
    SELECT id FROM pedidos
     WHERE prioridad IN ('urgente','emergencia') AND NOT despachada
)
SELECT count(*) FILTER (WHERE s.estado IN ('pendiente','compatible')
           AND NOT s.despachada) AS solicitudes,
       count(*) FILTER (WHERE s.prioridad IN ('urgente','emergencia') AND NOT s.despachada) AS urgentes_sin_entrega,
       count(DISTINCT s.paciente_id) AS pacientes_solicitantes,
       count(*) FILTER (WHERE s.estado = 'incompatible') AS incompatibles,
       coalesce(sum(CASE WHEN s.prueba_compatible THEN 1 ELSE 0 END), 0) AS con_prueba_compatible,
       count(*) FILTER (WHERE s.dni IS NULL OR btrim(s.dni) = '') AS documento_pendiente,
       (SELECT count(*) FROM pedidos_priorizados) AS solicitudes_priorizadas
  FROM pedidos s;

-- donantes
WITH historial AS (
    SELECT u.donante_id, count(DISTINCT u.id) AS unidades,
           bool_or('reactivo' IN (t.vih, t.hepatitis_b, t.hepatitis_c,
               t.sifilis, t.chagas, t.htlv)) AS tamizaje_reactivo
      FROM unidades_sangre u
      LEFT JOIN detalle_tamizaje t ON t.unidad_matriz_id = u.id
     WHERE u.donante_id IS NOT NULL
     GROUP BY u.donante_id HAVING count(DISTINCT u.id) > 0
), padron AS (
    SELECT d.*, coalesce(h.unidades, 0) AS unidades,
           coalesce(h.tamizaje_reactivo, false) AS tamizaje_reactivo
      FROM donantes d LEFT JOIN historial h ON h.donante_id = d.id
), seguimiento AS (
    SELECT id FROM padron WHERE diferido
    UNION
    SELECT id FROM padron WHERE tamizaje_reactivo
)
SELECT count(*) AS donantes,
       count(*) FILTER (WHERE diferido) AS diferidos,
       count(*) FILTER (WHERE NOT diferido AND ultima_donacion <= current_date - 90) AS intervalo_cumplido,
       count(*) FILTER (WHERE ultima_donacion IS NULL) AS sin_donacion_previa,
       count(*) FILTER (WHERE correo NOT ILIKE '%@example.test' AND correo LIKE '%@%') AS correo_no_demo,
       count(*) FILTER (WHERE unidades > 0) AS con_unidades_registradas,
       count(*) FILTER (WHERE tamizaje_reactivo) AS con_tamizaje_reactivo,
       (SELECT count(*) FROM (
           SELECT campana FROM donantes WHERE nullif(btrim(campana),'') IS NOT NULL
           GROUP BY campana HAVING count(*) >= 2
       ) grupos) AS campanas_recurrentes,
       (SELECT count(*) FROM seguimiento) AS donantes_seguimiento
  FROM padron;
