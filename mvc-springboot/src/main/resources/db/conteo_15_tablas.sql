-- Banco de Sangre: cantidad exacta de registros de sus 15 tablas.
-- Ejecutar en Query Tool de pgAdmin, conectado a bancosangre en localhost.
-- Consulta de solo lectura; UNION ALL conserva una fila por tabla.

SELECT 'usuarios' AS tabla, COUNT(*) AS registros FROM public.usuarios
UNION ALL
SELECT 'auditoria_logs', COUNT(*) FROM public.auditoria_logs
UNION ALL
SELECT 'alertas', COUNT(*) FROM public.alertas
UNION ALL
SELECT 'donantes', COUNT(*) FROM public.donantes
UNION ALL
SELECT 'unidades_sangre', COUNT(*) FROM public.unidades_sangre
UNION ALL
SELECT 'camaras_refrigeracion', COUNT(*) FROM public.camaras_refrigeracion
UNION ALL
SELECT 'detalle_tamizaje', COUNT(*) FROM public.detalle_tamizaje
UNION ALL
SELECT 'hemocomponentes', COUNT(*) FROM public.hemocomponentes
UNION ALL
SELECT 'pacientes', COUNT(*) FROM public.pacientes
UNION ALL
SELECT 'solicitudes_transfusionales', COUNT(*) FROM public.solicitudes_transfusionales
UNION ALL
SELECT 'detalle_pruebas_cruzadas', COUNT(*) FROM public.detalle_pruebas_cruzadas
UNION ALL
SELECT 'detalle_despachos', COUNT(*) FROM public.detalle_despachos
UNION ALL
SELECT 'eventos_hemovigilancia', COUNT(*) FROM public.eventos_hemovigilancia
UNION ALL
SELECT 'establecimientos_red', COUNT(*) FROM public.establecimientos_red
UNION ALL
SELECT 'solicitudes_interhospitalarias', COUNT(*) FROM public.solicitudes_interhospitalarias
ORDER BY tabla;
