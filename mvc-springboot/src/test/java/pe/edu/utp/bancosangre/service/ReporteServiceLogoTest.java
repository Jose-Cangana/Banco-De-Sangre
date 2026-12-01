package pe.edu.utp.bancosangre.service;

import com.lowagie.text.pdf.PdfName;
import com.lowagie.text.pdf.PdfReader;
import net.sf.jasperreports.engine.JREmptyDataSource;
import net.sf.jasperreports.engine.JRParameter;
import net.sf.jasperreports.engine.JasperCompileManager;
import net.sf.jasperreports.engine.JasperReport;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import javax.sql.DataSource;
import java.awt.Image;
import java.io.ByteArrayInputStream;
import java.net.URLClassLoader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.util.Map;
import java.util.jar.JarEntry;
import java.util.jar.JarOutputStream;
import java.util.zip.ZipInputStream;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ReporteServiceLogoTest {
    private static final String LOGO = "reports/img/logo-reporte.png";
    private static final String PLANTILLA = """
            <jasperReport xmlns="http://jasperreports.sourceforge.net/jasperreports"
              name="logo" whenNoDataType="AllSectionsNoDetail" pageWidth="120" pageHeight="100" columnWidth="100"
              leftMargin="10" rightMargin="10" topMargin="10" bottomMargin="10">
              <parameter name="LOGO" class="java.awt.Image"/>
              <title><band height="70">
                <rectangle><reportElement x="0" y="0" width="100" height="70"
                  mode="Opaque" backcolor="#171D38"/></rectangle>
                <image scaleImage="RetainShape" onErrorType="Error">
                  <reportElement x="10" y="5" width="50" height="60"/>
                  <imageExpression><![CDATA[$P{LOGO}]]></imageExpression>
                </image>
              </band></title>
            </jasperReport>
            """;

    private DataSource dataSource() throws Exception {
        DataSource fuente = mock(DataSource.class);
        when(fuente.getConnection()).thenReturn(mock(Connection.class));
        return fuente;
    }

    private ReporteService servicioDePrueba() throws Exception {
        JasperReport plantilla = JasperCompileManager.compileReport(
                new ByteArrayInputStream(PLANTILLA.getBytes(StandardCharsets.UTF_8)));
        return new ReporteService(dataSource()) {
            @Override
            public JasperReport obtenerReporte(String nombre) {
                return plantilla;
            }
        };
    }

    private Map<String, Object> parametros() {
        return Map.of("LOGO", "ruta-relativa-que-no-existe.png",
                JRParameter.REPORT_DATA_SOURCE, new JREmptyDataSource(1));
    }

    private void comprobarImagenPdf(byte[] archivo) throws Exception {
        PdfReader pdf = new PdfReader(archivo);
        try {
            var recursos = pdf.getPageN(1).getAsDict(PdfName.RESOURCES);
            var objetos = recursos.getAsDict(PdfName.XOBJECT);
            assertNotNull(objetos, "El PDF debe contener el logo incrustado");
            assertTrue(objetos.getKeys().stream().anyMatch(clave -> {
                var objeto = PdfReader.getPdfObject(objetos.get(clave));
                return objeto instanceof com.lowagie.text.pdf.PdfDictionary diccionario
                        && PdfName.IMAGE.equals(diccionario.getAsName(PdfName.SUBTYPE));
            }));
        } finally {
            pdf.close();
        }
    }

    @Test
    void incrustaLogoEnPdfEnSolicitudesRepetidasSinModificarParametros() throws Exception {
        ReporteService servicio = servicioDePrueba();
        for (int i = 0; i < 2; i++) {
            Map<String, Object> parametros = parametros();
            comprobarImagenPdf(servicio.generarPdf("logo", parametros));
            assertEquals("ruta-relativa-que-no-existe.png", parametros.get("LOGO"));
        }
    }

    @Test
    void incrustaLogoTambienEnExcel() throws Exception {
        byte[] archivo = servicioDePrueba().generarExcel("logo", parametros());
        boolean imagenEncontrada = false;
        try (ZipInputStream zip = new ZipInputStream(new ByteArrayInputStream(archivo))) {
            for (var entrada = zip.getNextEntry(); entrada != null; entrada = zip.getNextEntry()) {
                if (entrada.getName().startsWith("xl/media/")) {
                    imagenEncontrada = true;
                    assertNotNull(javax.imageio.ImageIO.read(new ByteArrayInputStream(zip.readAllBytes())));
                }
            }
        }
        assertTrue(imagenEncontrada, "El Excel debe incluir la imagen del encabezado");
    }

    @Test
    void cargaElRecursoDesdeUnJarSinDependerDelDirectorioActual(@TempDir Path directorio) throws Exception {
        Path jar = directorio.resolve("recursos.jar");
        try (var original = getClass().getClassLoader().getResourceAsStream(LOGO);
             JarOutputStream salida = new JarOutputStream(Files.newOutputStream(jar))) {
            assertNotNull(original);
            salida.putNextEntry(new JarEntry(LOGO));
            original.transferTo(salida);
            salida.closeEntry();
        }
        ClassLoader anterior = Thread.currentThread().getContextClassLoader();
        try (URLClassLoader cargador = new URLClassLoader(new java.net.URL[]{jar.toUri().toURL()}, null)) {
            assertEquals("jar", cargador.getResource(LOGO).getProtocol());
            Thread.currentThread().setContextClassLoader(cargador);
            assertNotNull(new ReporteService(dataSource()));
        } finally {
            Thread.currentThread().setContextClassLoader(anterior);
        }
    }

    @ParameterizedTest
    @ValueSource(strings = {"rpt_estatico_donantes", "rpt_dinamico_solicitudes",
            "rpt_dinamico_unidades_por_vencer", "rpt_dinamico_operacional_mensual",
            "rpt_dinamico_epidemiologico", "rpt_dinamico_unidades_perdidas",
            "rpt_dinamico_hemovigilancia", "rpt_dinamico_normativo", "rpt_dinamico_investigacion"})
    void todasLasPlantillasRecibenUnaImagen(String nombre) throws Exception {
        JasperReport reporte = new ReporteService(dataSource()).obtenerReporte(nombre);
        var logo = java.util.Arrays.stream(reporte.getParameters())
                .filter(p -> p.getName().equals("LOGO")).findFirst().orElseThrow();
        assertEquals(Image.class, logo.getValueClass());
    }
}
