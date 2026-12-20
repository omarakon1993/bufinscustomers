using bufinscustomers.Helpers;
using bufinscustomers.Models;
using bufinscustomers.Permisos;
using bufinscustomers.Services;
using ClosedXML.Excel;
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
namespace bufinscustomers.Controllers
{
    /// <summary>
    /// Informe de cajas (Churido &amp; Ucrania) — informe PERSONALIZADO: solo existe para las empresas asignadas a la
    /// opción de menú <c>INFORMES_CAJAS</c> (Gestor de menús → "Personalizada para empresas"). Cajas de 20 kg vendidas,
    /// precio por caja (ponderado) e ingresos por tipo de caja, en USD o COP, a partir de la hoja de cargue
    /// Z_Cajas_Churido (ver InformeCajasService). No usa IA: la regla de datos de IA solo permite tablas dbo.Modelo*.
    /// </summary>
    [ValidarSesion]
    [RequierePermiso(InformeCajasService.CodigoMenu)]
    public class InformeCajasController(
        InformeCajasService service,
        InformeTablasDatosService empresaService,
        MenuOpcionesService menuService,
        EmailService emailService,
        AuditoriaService auditoriaService) : BaseController
    {
        private static readonly string[] PaletaSeries =
            { "6366F1", "0EA5E9", "16A34A", "F59E0B", "EC4899", "8B5CF6", "14B8A6", "EF4444", "64748B" };

        private const string MimeExcel = InformeCorreoHelper.MimeExcel;

        public ActionResult Index()
        {
            var usuario = UsuarioSesionHelper.UsuarioActual;
            ViewBag.Empresas = EmpresasDelInforme();
            ViewBag.IdEmpresaUsuario = usuario?.IdEmpresa ?? 0;
            return View("~/Views/Informes/InformeCajas.cshtml");
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public JsonResult ObtenerOpciones(int idEmpresa, byte idEscenario)
        {
            try
            {
                if (!PuedeVerEmpresa(idEmpresa))
                    return Json(new { success = false, message = R("Common_SinPermisos") });

                var o = service.ObtenerOpciones(idEmpresa, idEscenario);
                return Json(new { success = true, meses = o.Meses.Select(m => new { anio = m.Anio, mes = m.Mes }), tipos = o.Tipos, hayDatos = o.HayDatos });
            }
            catch (Exception ex)
            {
                AppLogger.Error(ex, "InformeCajasController.ObtenerOpciones");
                return Json(new { success = false, message = MensajeError(ex) });
            }
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public JsonResult ConsultarReporte(FiltrosCajas filtros)
        {
            try
            {
                if (filtros == null || !PuedeVerEmpresa(filtros.IdEmpresa))
                    return Json(new { success = false, message = R("Common_SinPermisos") });

                var reporte = service.Construir(filtros);
                var json = Json(new { success = true, reporte });
                json.MaxJsonLength = int.MaxValue;
                return json;
            }
            catch (Exception ex)
            {
                AppLogger.Error(ex, "InformeCajasController.ConsultarReporte");
                return Json(new { success = false, message = R("CJ_ErrorServidor") });
            }
        }

        /// <summary>Excel con hojas de cajas, precio, ingresos, variación, estacionalidad y detalle mensual (las primeras con su gráfico nativo).</summary>
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult ExportarExcel(FiltrosCajas filtros)
        {
            try
            {
                if (filtros == null || !PuedeVerEmpresa(filtros.IdEmpresa))
                {
                    TempData["ErrorMessage"] = R("Common_SinPermisos");
                    return RedirectToAction("Index");
                }

                var reporte = service.Construir(filtros);
                if (reporte.SinDatos)
                {
                    TempData["InfoMessage"] = R("CJ_SinDatosDesc");
                    return RedirectToAction("Index");
                }

                string empresa = empresaService.ObtenerEmpresas().FirstOrDefault(e => e.Id == filtros.IdEmpresa)?.Nombre ?? "Empresa";
                byte[] bytes = GenerarExcel(reporte, service.ObtenerDetalle(filtros), empresa, filtros.IdEmpresa,
                    ExcelTemaHelper.Resolver(filtros.Tema, filtros.TemaP, filtros.TemaS, filtros.TemaA), filtros.Secciones);

                return File(bytes, MimeExcel, NombreArchivo(empresa, "xlsx"));
            }
            catch (Exception ex)
            {
                AppLogger.Error(ex, "InformeCajasController.ExportarExcel");
                TempData["ErrorMessage"] = R("CJ_ErrorExcel");
                return RedirectToAction("Index");
            }
        }

        /// <summary>
        /// Envía el informe por correo desde el botón Exportar: Excel + PDF (el que arma el navegador) como adjuntos y, en
        /// el cuerpo, los indicadores clave y las cifras del último periodo. El reporte se reconstruye en el servidor con los
        /// filtros recibidos (nunca se confía en cifras del navegador).
        /// </summary>
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult EnviarPorCorreo(FiltrosCajas filtros, string correos, bool incluirmeAMi = false,
            string mensaje = null, string pdfBase64 = null)
        {
            var usuario = UsuarioSesionHelper.UsuarioActual;
            if (usuario == null || filtros == null || !PuedeVerEmpresa(filtros.IdEmpresa))
                return Json(new { exito = false, mensaje = R("Common_SinPermisos") });
            if (!InformeCorreoHelper.TryDestinatarios(usuario, correos, incluirmeAMi, R, out var lista, out var error))
                return Json(new { exito = false, mensaje = error });

            try
            {
                var reporte = service.Construir(filtros);
                if (reporte.SinDatos)
                    return Json(new { exito = false, mensaje = R("CJ_SinDatosDesc") });

                bool esIngles = System.Threading.Thread.CurrentThread.CurrentUICulture.TwoLetterISOLanguageName == "en";
                string empresa = empresaService.ObtenerEmpresas().FirstOrDefault(e => e.Id == filtros.IdEmpresa)?.Nombre ?? "Empresa";
                string escenario = EscenarioCacheHelper.ObtenerEscenariosCacheados()
                    .FirstOrDefault(e => e.Id == filtros.IdEscenario)?.Nombre ?? ("#" + filtros.IdEscenario);
                var tema = ExcelTemaHelper.Resolver(filtros.Tema, filtros.TemaP, filtros.TemaS, filtros.TemaA);

                var adjuntos = InformeCorreoHelper.Adjuntos(NombreArchivo(empresa, "xlsx"),
                    GenerarExcel(reporte, service.ObtenerDetalle(filtros), empresa, filtros.IdEmpresa, tema, filtros.Secciones),
                    InformeCorreoHelper.PdfDesdeBase64(pdfBase64));

                ResumenParaCorreo(reporte, out string periodoUltimo, out var kpis, out var filas);
                string rango = EtiquetaMes(reporte.AnioDesde, reporte.MesDesde) + " – " + EtiquetaMes(reporte.AnioHasta, reporte.MesHasta);
                string quienEnvia = ((usuario.Nombre ?? "") + " " + (usuario.Apellidos ?? "")).Trim();
                var contexto = new List<(string etiqueta, string valor)>
                {
                    (R("CJ_Correo_Periodo"), rango), (R("CJ_Correo_Vista"), R("CJ_Agrupar_" + reporte.Agrupar)),
                    (R("CJ_LabelMoneda"), reporte.Moneda), (R("Common_LabelEscenario"), escenario)
                };

                emailService.EnviarInforme(
                    string.Join(", ", lista), R("CJ_PageTitle"), empresa, true, contexto, kpis,
                    string.Format(R("CJ_Correo_TablaTitulo"), periodoUltimo),
                    new[] { R("CJ_ColTipo"), R("CJ_Correo_ColCajas"), string.Format(R("CJ_Correo_ColPrecioFmt"), reporte.Moneda), R("CJ_Correo_ColVsAnterior") }, filas,
                    mensaje, quienEnvia, adjuntos, esIngles, ExcelLogoHelper.Png(filtros.IdEmpresa), tema);

                auditoriaService.RegistrarCambio(
                    AuditoriaTipo.Informes, AuditoriaAccion.Enviar, "InformeCajas", filtros.IdEmpresa.ToString(),
                    $"Informe de cajas enviado por correo a {string.Join(", ", lista)}: '{empresa}' — {rango}, escenario {filtros.IdEscenario}.",
                    null,
                    new { empresa, rango, vista = reporte.Agrupar, moneda = reporte.Moneda, escenario = filtros.IdEscenario, tipos = filtros.Tipos, destinatarios = lista, conPdf = adjuntos.Count > 1 },
                    filtros.IdEmpresa, entidadNombre: empresa, severidad: AuditoriaSeveridad.Advertencia);

                return Json(new { exito = true, mensaje = string.Format(R("Common_ExpCorreo_Exito"), string.Join(", ", lista)) });
            }
            catch (Exception ex)
            {
                AppLogger.Error(ex, "InformeCajasController.EnviarPorCorreo");
                return Json(new { exito = false, mensaje = R("Common_ExpCorreo_Error") });
            }
        }

        /// <summary>Cifras del cuerpo del correo (los indicadores de la pantalla + cifras por tipo del último periodo).</summary>
        private void ResumenParaCorreo(CjReporte r, out string periodoUltimo,
            out List<(string etiqueta, string valor, string detalle, int signo)> kpis,
            out List<(string[] celdas, int signo)> filas)
        {
            kpis = new List<(string etiqueta, string valor, string detalle, int signo)>();
            filas = new List<(string[] celdas, int signo)>();
            periodoUltimo = "";
            int u = r.IdxUltimo;
            if (u < 0) return;

            bool usd = r.Moneda == "USD";
            string Cajas(decimal v) => v.ToString("#,##0", CultureInfo.CurrentCulture);
            string Precio(decimal v) => v.ToString(usd ? "#,##0.00#" : "#,##0", CultureInfo.CurrentCulture);
            string Dinero(decimal v) => v.ToString("#,##0", CultureInfo.CurrentCulture) + " " + r.Moneda;
            string Pct(decimal v) => (v * 100m).ToString("+0.0;-0.0;0.0") + " %";
            int Signo(decimal? v) => !v.HasValue ? 0 : (v.Value > 0 ? 1 : (v.Value < 0 ? -1 : 0));

            var p = r.Periodos[u];
            periodoUltimo = EtiquetaPeriodo(p, r.Agrupar);
            string comparable = EtiquetaPeriodo(new CjPeriodo { Anio = p.Anio - 1, Sub = p.Sub }, r.Agrupar);
            string etUltimo = periodoUltimo;   // (un parámetro out no se puede usar dentro de la función local)
            string Sub(decimal? v) => v.HasValue ? Pct(v.Value) + " " + string.Format(R("CJ_VsFmt"), comparable) : string.Format(R("CJ_EnFmt"), etUltimo);

            var t = r.Total;
            kpis.Add((R("CJ_KpiCajas"), Cajas(t.Cajas[u].Value), Sub(t.VarCajas[u]), Signo(t.VarCajas[u])));
            if (t.Precio[u].HasValue)
                kpis.Add((R("CJ_KpiPrecio"), Precio(t.Precio[u].Value) + " " + r.Moneda, Sub(t.VarPrecio[u]), Signo(t.VarPrecio[u])));
            if (t.Ingreso[u].HasValue)
                kpis.Add((R("CJ_KpiIngreso"), Dinero(t.Ingreso[u].Value), Sub(t.VarIngreso[u]), Signo(t.VarIngreso[u])));
            if (r.Acumulado != null)
                kpis.Add((string.Format(R("CJ_KpiAcumuladoFmt"), r.Acumulado.Anio), Cajas(r.Acumulado.Cajas),
                    r.Acumulado.Variacion.HasValue
                        ? Pct(r.Acumulado.Variacion.Value) + " " + string.Format(R("CJ_VsFmt"), (r.Acumulado.Anio - 1) + " (" + R("CJ_HastaMesFmt").Replace("{0}", NombreMes(r.Acumulado.MesCorte)) + ")")
                        : string.Format(R("CJ_HastaMesFmt"), NombreMes(r.Acumulado.MesCorte)),
                    Signo(r.Acumulado.Variacion)));
            if (r.TipoLider != null)
                kpis.Add((R("CJ_KpiLider"), r.TipoLider.Tipo, string.Format(R("CJ_LiderSubFmt"), (r.TipoLider.Valor * 100m).ToString("0.0")), 0));

            foreach (var s in r.Series.Where(x => x.Cajas[u].HasValue))
            {
                decimal? v = s.VarCajas[u];
                filas.Add((new[] { s.Tipo, Cajas(s.Cajas[u].Value), s.Precio[u].HasValue ? Precio(s.Precio[u].Value) : "—", v.HasValue ? Pct(v.Value) : "—" }, Signo(v)));
            }
        }

        // ---------- Acceso ----------

        /// <summary>Empresas para las que existe el informe Y a las que el usuario tiene acceso.</summary>
        private List<Empresas> EmpresasDelInforme()
        {
            var todas = empresaService.ObtenerEmpresas();
            var delMenu = menuService.ObtenerIdsEmpresasDeOpcion(InformeCajasService.CodigoMenu);
            if (delMenu.Count > 0)
                todas = todas.Where(e => delMenu.Contains(e.Id)).ToList();

            if (!UsuarioSesionHelper.EsSuperAdmin())
            {
                var permitidas = EmpresaAccesoHelper.ObtenerIdsEmpresasPermitidas(UsuarioSesionHelper.UsuarioActual) ?? new List<int>();
                todas = todas.Where(e => permitidas.Contains(e.Id)).ToList();
            }
            return todas;
        }

        private bool PuedeVerEmpresa(int idEmpresa)
        {
            return EmpresasDelInforme().Any(e => e.Id == idEmpresa);
        }

        // ---------- Excel ----------

        /// <summary>Libro de Excel del informe: lo usan la descarga y el correo. Solo las hojas de las secciones expandidas.</summary>
        private byte[] GenerarExcel(CjReporte reporte, List<CjDetalle> detalle, string empresa, int idEmpresa, TemaInforme tema, string secciones)
        {
            var etiquetas = reporte.Periodos.Select(p => EtiquetaPeriodo(p, reporte.Agrupar)).ToList();
            string hojaCajas = R("CJ_XlsHojaCajas"), hojaPrecio = R("CJ_XlsHojaPrecio"), hojaIng = R("CJ_XlsHojaIngresos"),
                   hojaVar = R("CJ_XlsHojaVariacion"), hojaEst = R("CJ_XlsHojaEstacionalidad"), hojaDet = R("CJ_XlsHojaDetalle");
            string total = R("CJ_TotalGeneral");
            string fmtCajas = "#,##0", fmtDinero = "#,##0", fmtPrecio = reporte.Moneda == "USD" ? "#,##0.000" : "#,##0";
            int n = etiquetas.Count, filaEnc = 4, colTotal = 2 + reporte.Series.Count;

            byte[] bytes;
            using (var wb = new XLWorkbook())
            {
                // Tabla "periodos en filas, tipos en columnas + total": es lo que pide el gráfico nativo.
                IXLWorksheet Tabla(string hoja, string titulo, Func<CjSerie, decimal?[]> valores, string formato, bool conTotalRango, Func<CjSerie, decimal?> totalRango)
                {
                    var ws = wb.Worksheets.Add(hoja);
                    EscribirEncabezadoHoja(ws, titulo + " — " + empresa, reporte);
                    ws.Cell(filaEnc, 1).Value = R("CJ_XlsColPeriodo");
                    for (int s = 0; s < reporte.Series.Count; s++) ws.Cell(filaEnc, 2 + s).Value = reporte.Series[s].Tipo;
                    ws.Cell(filaEnc, colTotal).Value = total;
                    for (int i = 0; i < n; i++)
                    {
                        ws.Cell(filaEnc + 1 + i, 1).Value = etiquetas[i];
                        for (int s = 0; s < reporte.Series.Count; s++) EscribirValor(ws.Cell(filaEnc + 1 + i, 2 + s), valores(reporte.Series[s])[i], formato);
                        EscribirValor(ws.Cell(filaEnc + 1 + i, colTotal), valores(reporte.Total)[i], formato);
                    }
                    int ultima = filaEnc + n;
                    if (conTotalRango)
                    {
                        ultima++;
                        ws.Cell(ultima, 1).Value = R("CJ_ColTotalRango");
                        for (int s = 0; s < reporte.Series.Count; s++) EscribirValor(ws.Cell(ultima, 2 + s), totalRango(reporte.Series[s]), formato);
                        EscribirValor(ws.Cell(ultima, colTotal), totalRango(reporte.Total), formato);
                    }
                    return ws;
                }

                var wsC = Tabla(hojaCajas, R("CJ_TablaCajasTitulo"), s => s.Cajas, fmtCajas, true, s => s.TotalCajas);
                // Participación de cada tipo en las cajas del rango.
                int filaPart = filaEnc + n + 2;
                wsC.Cell(filaPart, 1).Value = R("CJ_ColParticipacion");
                for (int s = 0; s < reporte.Series.Count; s++) EscribirValor(wsC.Cell(filaPart, 2 + s), reporte.Series[s].ParticipacionRango, "0.0%");
                EscribirValor(wsC.Cell(filaPart, colTotal), reporte.Total.ParticipacionRango, "0.0%");
                EstiloTabla(wsC, filaEnc, filaPart, colTotal, tema);

                var wsP = Tabla(hojaPrecio, R("CJ_TablaPreciosTitulo") + " (" + reporte.Moneda + ")", s => s.Precio, fmtPrecio, true, s => s.PrecioPromedio);
                int colTrm = colTotal + 1;
                wsP.Cell(filaEnc, colTrm).Value = R("CJ_ColTrm");
                for (int i = 0; i < n; i++) EscribirValor(wsP.Cell(filaEnc + 1 + i, colTrm), reporte.Trm[i], "#,##0.00");
                EstiloTabla(wsP, filaEnc, filaEnc + n + 1, colTrm, tema);

                var wsI = Tabla(hojaIng, R("CJ_TablaIngresosTitulo") + " (" + reporte.Moneda + ")", s => s.Ingreso, fmtDinero, true, s => s.TotalIngreso);
                EstiloTabla(wsI, filaEnc, filaEnc + n + 1, colTotal, tema);

                // --- Variación %: tres bloques (cajas, precio, ingresos) uno bajo otro; el gráfico va en el primero.
                var wv = wb.Worksheets.Add(hojaVar);
                EscribirEncabezadoHoja(wv, R("CJ_TablaVariacionTitulo") + " — " + empresa, reporte);
                int fila = filaEnc;
                var bloques = new (string titulo, Func<CjSerie, decimal?[]> v)[]
                {
                    (R("CJ_VarCajasTitulo"), s => s.VarCajas), (R("CJ_VarPrecioTitulo"), s => s.VarPrecio), (R("CJ_VarIngresoTitulo"), s => s.VarIngreso)
                };
                for (int b = 0; b < bloques.Length; b++)
                {
                    wv.Cell(fila - 1, 1).Value = bloques[b].titulo;
                    wv.Cell(fila - 1, 1).Style.Font.Bold = true;
                    wv.Cell(fila, 1).Value = R("CJ_XlsColPeriodo");
                    for (int s = 0; s < reporte.Series.Count; s++) wv.Cell(fila, 2 + s).Value = reporte.Series[s].Tipo;
                    wv.Cell(fila, colTotal).Value = total;
                    for (int i = 0; i < n; i++)
                    {
                        wv.Cell(fila + 1 + i, 1).Value = etiquetas[i];
                        for (int s = 0; s < reporte.Series.Count; s++) EscribirValor(wv.Cell(fila + 1 + i, 2 + s), bloques[b].v(reporte.Series[s])[i], "0.0%");
                        EscribirValor(wv.Cell(fila + 1 + i, colTotal), bloques[b].v(reporte.Total)[i], "0.0%");
                    }
                    var enc = wv.Range(fila, 1, fila, colTotal);
                    enc.Style.Font.Bold = true;
                    enc.Style.Fill.BackgroundColor = ExcelTemaHelper.Principal(tema);
                    enc.Style.Font.FontColor = XLColor.White;
                    enc.Style.Alignment.Horizontal = XLAlignmentHorizontalValues.Center;
                    var cuerpo = wv.Range(fila, 1, fila + n, colTotal);
                    cuerpo.Style.Border.OutsideBorder = XLBorderStyleValues.Thin;
                    cuerpo.Style.Border.InsideBorder = XLBorderStyleValues.Hair;
                    cuerpo.Style.Border.OutsideBorderColor = XLColor.FromColor(Color.LightGray);
                    fila += n + 4;
                }
                wv.Column(1).Style.Font.Bold = true;
                wv.Columns().AdjustToContents();

                // --- Estacionalidad: meses en filas, un año por columna.
                var we = wb.Worksheets.Add(hojaEst);
                EscribirEncabezadoHoja(we, R("CJ_EstacionalidadTitulo") + " — " + empresa, reporte);
                var nombresMes = NombresMesCortos();
                we.Cell(filaEnc, 1).Value = R("CJ_ColMes");
                for (int a = 0; a < reporte.Estacionalidad.Count; a++) we.Cell(filaEnc, 2 + a).Value = reporte.Estacionalidad[a].Anio.ToString();
                for (int m = 0; m < 12; m++)
                {
                    we.Cell(filaEnc + 1 + m, 1).Value = nombresMes[m];
                    for (int a = 0; a < reporte.Estacionalidad.Count; a++) EscribirValor(we.Cell(filaEnc + 1 + m, 2 + a), reporte.Estacionalidad[a].Cajas[m], fmtCajas);
                }
                EstiloTabla(we, filaEnc, filaEnc + 12, 1 + reporte.Estacionalidad.Count, tema);

                // --- Detalle mensual por tipo (lo cargado + lo derivado).
                var wd = wb.Worksheets.Add(hojaDet);
                EscribirEncabezadoHoja(wd, R("CJ_DetalleTitulo") + " — " + empresa, reporte);
                string[] cab = { R("CJ_ColTipo"), R("CJ_XlsColAnio"), R("CJ_ColMes"), R("CJ_ColCajasUnd"), R("CJ_ColCajas20"), R("CJ_ColValorCop"), R("CJ_ColTrm"), R("CJ_ColIngresoUsd"), R("CJ_ColPrecioUsd"), R("CJ_ColPrecioCop") };
                for (int c = 0; c < cab.Length; c++) wd.Cell(filaEnc, 1 + c).Value = cab[c];
                for (int i = 0; i < detalle.Count; i++)
                {
                    var d = detalle[i]; int rr = filaEnc + 1 + i;
                    wd.Cell(rr, 1).Value = d.Tipo;
                    wd.Cell(rr, 2).Value = d.Anio;
                    wd.Cell(rr, 3).Value = nombresMes[d.Mes - 1];
                    EscribirValor(wd.Cell(rr, 4), d.CajasUnd, "#,##0");
                    EscribirValor(wd.Cell(rr, 5), d.Cajas20Kg, "#,##0.0");
                    EscribirValor(wd.Cell(rr, 6), d.ValorCop, "#,##0");
                    EscribirValor(wd.Cell(rr, 7), d.Trm, "#,##0.00");
                    EscribirValor(wd.Cell(rr, 8), d.IngresoUsd, "#,##0.00");
                    EscribirValor(wd.Cell(rr, 9), d.PrecioUsd, "#,##0.000");
                    EscribirValor(wd.Cell(rr, 10), d.PrecioCop, "#,##0");
                }
                EstiloTabla(wd, filaEnc, filaEnc + Math.Max(1, detalle.Count), cab.Length, tema);

                // Solo las hojas de las secciones expandidas (sin filtro = todas). Si no quedara ninguna, se conserva la de cajas.
                var quitar = new List<string>();
                bool Inc(params string[] ids) => ids.Any(i => SeccionesInforme.Incluye(secciones, i));
                if (!Inc("cajas", "tcajas")) quitar.Add(hojaCajas);
                if (!Inc("precio", "tprecios")) quitar.Add(hojaPrecio);
                if (!Inc("tingresos")) quitar.Add(hojaIng);
                if (!Inc("variacion")) quitar.Add(hojaVar);
                if (!Inc("mezcla")) quitar.Add(hojaEst);
                if (!Inc("tcajas")) quitar.Add(hojaDet);
                if (quitar.Count >= wb.Worksheets.Count) quitar.Remove(hojaCajas);
                foreach (var nombre in quitar) { if (wb.Worksheets.TryGetWorksheet(nombre, out _)) wb.Worksheets.Delete(nombre); }

                // Logo de la empresa (si tiene) junto al título de cada hoja; sin logo el libro queda igual que siempre.
                ExcelLogoHelper.ColocarEnTodas(wb, ExcelLogoHelper.Obtener(idEmpresa));
                using (var ms = new MemoryStream()) { wb.SaveAs(ms); bytes = ms.ToArray(); }

                int fin = filaEnc + n;
                List<SerieGraficoExcel> SeriesTipos(Func<CjSerie, decimal?[]> v) =>
                    reporte.Series.Select((s, i) => new SerieGraficoExcel
                    {
                        Nombre = s.Tipo, Columna = 2 + i, ColorHex = ColorSerie(tema, i), Valores = v(s).Select(x => (double?)x).ToList()
                    }).ToList();

                if (!quitar.Contains(hojaCajas))
                    bytes = AgregarGraficoSeguro(bytes, hojaCajas, R("CJ_GraficoCajasTitulo"), false, filaEnc, fin, etiquetas, SeriesTipos(s => s.Cajas), "#,##0", colTotal + 1);
                if (!quitar.Contains(hojaPrecio))
                    bytes = AgregarGraficoSeguro(bytes, hojaPrecio, R("CJ_GraficoPrecioTitulo"), false, filaEnc, fin, etiquetas, SeriesTipos(s => s.Precio), reporte.Moneda == "USD" ? "0.00" : "#,##0", colTrm + 1);
                if (!quitar.Contains(hojaIng))
                    bytes = AgregarGraficoSeguro(bytes, hojaIng, R("CJ_TablaIngresosTitulo"), true, filaEnc, fin, etiquetas, SeriesTipos(s => s.Ingreso), "#,##0", colTotal + 1);
                if (!quitar.Contains(hojaVar))
                    bytes = AgregarGraficoSeguro(bytes, hojaVar, R("CJ_VarCajasTitulo"), true, filaEnc, fin, etiquetas, SeriesTipos(s => s.VarCajas), "0%", colTotal + 1);
                if (!quitar.Contains(hojaEst))
                {
                    var anios = reporte.Estacionalidad.Select((a, i) => new SerieGraficoExcel
                    {
                        Nombre = a.Anio.ToString(), Columna = 2 + i, ColorHex = ColorSerie(tema, i), Valores = a.Cajas.Select(x => (double?)x).ToList()
                    }).ToList();
                    bytes = AgregarGraficoSeguro(bytes, hojaEst, R("CJ_EstacionalidadTitulo"), false, filaEnc, filaEnc + 12, nombresMes.ToList(), anios, "#,##0", 3 + reporte.Estacionalidad.Count);
                }
            }
            return bytes;
        }

        private static string NombreArchivo(string empresa, string extension)
        {
            string nombre = $"Cajas_{empresa}_{DateTime.Now:yyyyMMdd_HHmmss}.{extension}";
            return string.Join("_", nombre.Split(Path.GetInvalidFileNameChars()));
        }

        private static string[] NombresMesCortos()
        {
            return CultureInfo.CurrentUICulture.DateTimeFormat.AbbreviatedMonthNames.Take(12)
                .Select(m => (m ?? "").TrimEnd('.')).ToArray();
        }

        private new static string NombreMes(int mes) { return NombresMesCortos()[Math.Min(12, Math.Max(1, mes)) - 1]; }

        private static string EtiquetaMes(int anio, int mes) { return NombreMes(mes) + " " + anio; }

        private string EtiquetaPeriodo(CjPeriodo p, string agrupar)
        {
            switch (agrupar)
            {
                case "Mes": return EtiquetaMes(p.Anio, p.Sub);
                case "Semestre": return string.Format(R("CJ_PeriodoSemestreFmt"), p.Sub, p.Anio);
                default: return p.Anio.ToString();
            }
        }

        private void EscribirEncabezadoHoja(IXLWorksheet ws, string titulo, CjReporte r)
        {
            ws.Cell(1, 1).Value = titulo;
            ws.Cell(1, 1).Style.Font.Bold = true;
            ws.Cell(1, 1).Style.Font.FontSize = 14;
            ws.Cell(2, 1).Value = string.Format(R("CJ_XlsSubtituloFmt"), EtiquetaMes(r.AnioDesde, r.MesDesde), EtiquetaMes(r.AnioHasta, r.MesHasta),
                R("CJ_Agrupar_" + r.Agrupar), r.Moneda, DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
            ws.Cell(2, 1).Style.Font.FontColor = XLColor.Gray;
        }

        private static void EscribirValor(IXLCell celda, decimal? valor, string formato)
        {
            if (!valor.HasValue) return;
            celda.Value = (double)valor.Value;
            celda.Style.NumberFormat.Format = formato;
        }

        /// <summary>Color de la serie i del gráfico de Excel: con el tema Bufins la paleta de siempre; con otro tema, tonos de su paleta.</summary>
        private static string ColorSerie(TemaInforme tema, int i)
        {
            bool bufins = tema == null || (string.Equals(tema.Primario, "#6366F1", StringComparison.OrdinalIgnoreCase) && string.Equals(tema.Strong, "#583AFF", StringComparison.OrdinalIgnoreCase));
            return bufins ? PaletaSeries[i % PaletaSeries.Length] : TemaInforme.SinAlmohadilla(tema.Serie[i % tema.Serie.Length]);
        }

        private static void EstiloTabla(IXLWorksheet ws, int filaEnc, int filaFin, int colFin, TemaInforme tema)
        {
            var enc = ws.Range(filaEnc, 1, filaEnc, colFin);
            enc.Style.Font.Bold = true;
            enc.Style.Fill.BackgroundColor = ExcelTemaHelper.Principal(tema);
            enc.Style.Font.FontColor = XLColor.White;
            enc.Style.Alignment.Horizontal = XLAlignmentHorizontalValues.Center;
            var cuerpo = ws.Range(filaEnc, 1, filaFin, colFin);
            cuerpo.Style.Border.OutsideBorder = XLBorderStyleValues.Thin;
            cuerpo.Style.Border.InsideBorder = XLBorderStyleValues.Hair;
            cuerpo.Style.Border.OutsideBorderColor = XLColor.FromColor(Color.LightGray);
            ws.Column(1).Style.Font.Bold = true;
            ws.Columns().AdjustToContents();
            ws.SheetView.Freeze(filaEnc, 1);
        }

        /// <summary>El gráfico nativo es un extra: si falla se entrega el Excel sin él (los datos nunca se pierden).</summary>
        private static byte[] AgregarGraficoSeguro(byte[] bytes, string hoja, string titulo, bool barras, int filaEnc, int filaFin,
            List<string> categorias, List<SerieGraficoExcel> series, string formatoEje, int columnaAncla)
        {
            try
            {
                return ExcelChartHelper.AgregarGrafico(bytes, hoja, titulo, barras, filaEnc, filaEnc + 1, filaFin, 1,
                    categorias, series, formatoEje, columnaAncla, filaEnc - 1);
            }
            catch (Exception ex)
            {
                AppLogger.Error(ex, "InformeCajasController.ExportarExcel (gráfico " + hoja + ")");
                return bytes;
            }
        }
    }
}
