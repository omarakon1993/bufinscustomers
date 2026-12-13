using bufinscustomers.Models;
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace bufinscustomers.Services
{
    /// <summary>
    /// Informe de cajas (Churido &amp; Ucrania). Fuente: <c>dbo.Ini_Cajas_Churido</c> (hoja de cargue personalizada
    /// Z_Cajas_Churido), una fila por empresa / tipo de caja / año / mes con las cajas vendidas (por unidad y
    /// equivalentes de 20 kg), el valor en COP y la TRM promedio del mes.
    /// <para>
    /// Cálculos (replican el Excel «InformeCajasChurido»): ingreso en USD = valor COP / TRM; precio por caja =
    /// ingreso / cajas de 20 kg, es decir, PONDERADO por cajas (en un periodo largo no es el promedio simple de los
    /// precios mensuales). Con moneda COP el ingreso es el valor cargado y el precio = valor / cajas de 20 kg.
    /// Las filas repetidas del mismo tipo/año/mes se SUMAN. En USD, una fila sin TRM (o con TRM 0) no entra al precio
    /// ni al ingreso (sí a las cajas), para que el precio no se distorsione.
    /// </para>
    /// <para>
    /// Variación = periodo contra el MISMO periodo del año anterior; un rango parcial (p. ej. enero–octubre) se compara
    /// contra los mismos meses del año previo y no contra el año completo (es la «Variación a Oct» del Excel).
    /// </para>
    /// Sin IA a propósito: la regla de datos de IA solo permite las tablas <c>dbo.Modelo*</c>.
    /// </summary>
    public class InformeCajasService : BaseService
    {
        public const string CodigoMenu = "INFORMES_CAJAS";
        // Tabla fija (no viene del usuario): hoja personalizada del Gestor de hojas de cargue.
        private const string Tabla = "dbo.Ini_Cajas_Churido";

        private class Registro
        {
            public string Tipo;
            public int Anio;
            public int Mes;
            public decimal Und;
            public decimal Cajas;       // cajas de 20 kg
            public decimal ValorCop;
            public decimal? Trm;        // null / <= 0 = sin TRM
        }

        /// <summary>Acumulador de un periodo: cajas, y el ingreso con las cajas que lo respaldan (para el precio ponderado).</summary>
        private class Acum
        {
            public decimal Cajas;
            public decimal CajasConPrecio;
            public decimal Ingreso;
            public bool TieneIngreso;
        }

        // ---------- Lectura ----------

        private List<Registro> LeerRegistros(int idEmpresa, byte idEscenario)
        {
            var crudos = new List<Registro>();
            using (var cn = new SqlConnection(CadenaConexion))
            using (var cmd = new SqlCommand(
                "SELECT TipoCaja, [Año] AS Anio, Mes, CajasUnd, Cajas20Kg, ValorCajas, TrmPromMes FROM " + Tabla +
                " WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario, 1) = @IdEscenario" +
                "   AND NULLIF(LTRIM(RTRIM(TipoCaja)), '') IS NOT NULL", cn))
            {
                cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
                cmd.Parameters.AddWithValue("@IdEscenario", idEscenario);
                cn.Open();
                using (var r = cmd.ExecuteReader())
                {
                    while (r.Read())
                    {
                        if (!int.TryParse(Convert.ToString(r["Anio"])?.Trim(), NumberStyles.Integer, CultureInfo.InvariantCulture, out int anio))
                            continue;
                        int mes = ParsearMes(Convert.ToString(r["Mes"]));
                        if (mes < 1) continue;
                        decimal? trm = r["TrmPromMes"] == DBNull.Value ? (decimal?)null : Convert.ToDecimal(r["TrmPromMes"]);
                        crudos.Add(new Registro
                        {
                            Tipo = Convert.ToString(r["TipoCaja"]).Trim(),
                            Anio = anio,
                            Mes = mes,
                            Und = r["CajasUnd"] == DBNull.Value ? 0m : Convert.ToDecimal(r["CajasUnd"]),
                            Cajas = r["Cajas20Kg"] == DBNull.Value ? 0m : Convert.ToDecimal(r["Cajas20Kg"]),
                            ValorCop = r["ValorCajas"] == DBNull.Value ? 0m : Convert.ToDecimal(r["ValorCajas"]),
                            Trm = trm.HasValue && trm.Value > 0m ? trm : null
                        });
                    }
                }
            }
            // Un registro sin cajas ni valor no aporta nada.
            return crudos.Where(x => x.Cajas != 0m || x.ValorCop != 0m).ToList();
        }

        /// <summary>Mes 1-12 desde "1", "01", "Ene"… (solo números); 0 si no se reconoce.</summary>
        private static int ParsearMes(string texto)
        {
            if (string.IsNullOrWhiteSpace(texto)) return 0;
            var m = System.Text.RegularExpressions.Regex.Match(texto, @"\d+");
            if (!m.Success || !int.TryParse(m.Value, out int n)) return 0;
            return n >= 1 && n <= 12 ? n : 0;
        }

        public CjOpciones ObtenerOpciones(int idEmpresa, byte idEscenario)
        {
            var regs = LeerRegistros(idEmpresa, idEscenario);
            return new CjOpciones
            {
                HayDatos = regs.Count > 0,
                Meses = regs.Select(x => new { x.Anio, x.Mes }).Distinct()
                    .OrderBy(m => m.Anio).ThenBy(m => m.Mes)
                    .Select(m => new CjMes { Anio = m.Anio, Mes = m.Mes }).ToList(),
                Tipos = regs.Select(x => x.Tipo).Distinct(StringComparer.OrdinalIgnoreCase)
                    .OrderBy(x => x, StringComparer.CurrentCultureIgnoreCase).ToList()
            };
        }

        // ---------- Reporte ----------

        private static int ClaveMes(int anio, int mes) { return anio * 12 + (mes - 1); }

        private static int SubPeriodo(string agrupar, int mes)
        {
            if (agrupar == "Mes") return mes;
            if (agrupar == "Semestre") return mes <= 6 ? 1 : 2;
            return 0;
        }

        private static string NormalizarAgrupar(string a) { return a == "Mes" || a == "Semestre" ? a : "Anio"; }

        public CjReporte Construir(FiltrosCajas f)
        {
            return ConstruirConRegistros(f, LeerRegistros(f.IdEmpresa, f.IdEscenario));
        }

        /// <summary>Filas del detalle mensual (tipo × mes) del rango y los tipos elegidos, para la hoja «Detalle» del Excel.</summary>
        public List<CjDetalle> ObtenerDetalle(FiltrosCajas f)
        {
            return DetalleDeRegistros(f, LeerRegistros(f.IdEmpresa, f.IdEscenario));
        }

        private static (int ini, int fin) RangoClaves(FiltrosCajas f)
        {
            int ini = ClaveMes(f.AnioDesde, Math.Min(12, Math.Max(1, f.MesDesde)));
            int fin = ClaveMes(f.AnioHasta, Math.Min(12, Math.Max(1, f.MesHasta)));
            if (fin < ini) { int t = ini; ini = fin; fin = t; }
            return (ini, fin);
        }

        private static List<Registro> FiltrarTipos(FiltrosCajas f, List<Registro> registros)
        {
            var tiposFiltro = (f.Tipos ?? new List<string>()).Select(t => (t ?? "").Trim().ToUpperInvariant()).Where(t => t.Length > 0).ToList();
            return registros.Where(x => tiposFiltro.Count == 0 || tiposFiltro.Contains(x.Tipo.ToUpperInvariant())).ToList();
        }

        private List<CjDetalle> DetalleDeRegistros(FiltrosCajas f, List<Registro> registros)
        {
            var (ini, fin) = RangoClaves(f);
            return FiltrarTipos(f, registros)
                .Where(x => { int k = ClaveMes(x.Anio, x.Mes); return k >= ini && k <= fin; })
                .GroupBy(x => new { Tipo = x.Tipo.ToUpperInvariant(), x.Anio, x.Mes })
                .Select(g =>
                {
                    decimal cajas = g.Sum(x => x.Cajas), valor = g.Sum(x => x.ValorCop);
                    var conTrm = g.Where(x => x.Trm.HasValue).ToList();
                    decimal? trm = conTrm.Count > 0 ? conTrm.Average(x => x.Trm.Value) : (decimal?)null;
                    decimal? ingUsd = conTrm.Count > 0 ? conTrm.Sum(x => x.ValorCop / x.Trm.Value) : (decimal?)null;
                    decimal cajasUsd = conTrm.Sum(x => x.Cajas);
                    return new CjDetalle
                    {
                        Tipo = g.First().Tipo, Anio = g.Key.Anio, Mes = g.Key.Mes,
                        CajasUnd = g.Sum(x => x.Und), Cajas20Kg = cajas, ValorCop = valor, Trm = trm, IngresoUsd = ingUsd,
                        PrecioUsd = ingUsd.HasValue && cajasUsd > 0m ? ingUsd.Value / cajasUsd : (decimal?)null,
                        PrecioCop = cajas > 0m ? valor / cajas : (decimal?)null
                    };
                })
                .OrderBy(d => d.Anio).ThenBy(d => d.Mes).ThenBy(d => d.Tipo, StringComparer.CurrentCultureIgnoreCase)
                .ToList();
        }

        /// <summary>Todo el cálculo del informe a partir de los registros ya leídos (separado para poder probarlo sin BD).</summary>
        private CjReporte ConstruirConRegistros(FiltrosCajas f, List<Registro> registros)
        {
            string agrupar = NormalizarAgrupar(f.Agrupar);
            bool usd = !string.Equals(f.Moneda, "COP", StringComparison.OrdinalIgnoreCase);
            var (ini, fin) = RangoClaves(f);

            var reporte = new CjReporte
            {
                Agrupar = agrupar,
                Moneda = usd ? "USD" : "COP",
                AnioDesde = ini / 12, MesDesde = (ini % 12) + 1,
                AnioHasta = fin / 12, MesHasta = (fin % 12) + 1
            };

            var todos = FiltrarTipos(f, registros);
            var regs = todos.Where(x => { int k = ClaveMes(x.Anio, x.Mes); return k >= ini && k <= fin; }).ToList();
            if (regs.Count == 0)
            {
                reporte.SinDatos = true;
                return reporte;
            }

            // Comparable: los MISMOS meses del año anterior (rango desplazado 12 meses), reubicados en el año actual para
            // que caigan en el mismo periodo. Un rango parcial se compara contra los mismos meses y no contra el año completo.
            var previos = todos.Where(x => { int k = ClaveMes(x.Anio, x.Mes); return k >= ini - 12 && k <= fin - 12; })
                .Select(x => new Registro { Tipo = x.Tipo, Anio = x.Anio + 1, Mes = x.Mes, Und = x.Und, Cajas = x.Cajas, ValorCop = x.ValorCop, Trm = x.Trm })
                .ToList();

            var periodos = regs.Select(x => new { x.Anio, Sub = SubPeriodo(agrupar, x.Mes) })
                .Distinct().OrderBy(p => p.Anio).ThenBy(p => p.Sub).ToList();
            reporte.Periodos = periodos.Select(p => new CjPeriodo { Anio = p.Anio, Sub = p.Sub }).ToList();
            var indice = new Dictionary<(int, int), int>();
            for (int i = 0; i < periodos.Count; i++) indice[(periodos[i].Anio, periodos[i].Sub)] = i;
            int n = periodos.Count;

            // Cajas totales de cada periodo (denominador de la participación).
            var totalPorPeriodo = Acumular(regs, agrupar, usd);

            var series = new List<CjSerie>();
            foreach (var g in regs.GroupBy(x => x.Tipo.ToUpperInvariant()))
            {
                var prevTipo = previos.Where(x => x.Tipo.ToUpperInvariant() == g.Key).ToList();
                series.Add(ConstruirSerie(reporte, g.First().Tipo, g.ToList(), prevTipo, agrupar, usd, indice, n, totalPorPeriodo));
            }
            reporte.Total = ConstruirSerie(reporte, null, regs, previos, agrupar, usd, indice, n, totalPorPeriodo);
            decimal cajasRango = reporte.Total.TotalCajas;
            foreach (var s in series) s.ParticipacionRango = cajasRango > 0m ? s.TotalCajas / cajasRango : (decimal?)null;
            reporte.Total.ParticipacionRango = cajasRango > 0m ? 1m : (decimal?)null;
            reporte.Series = series.OrderByDescending(x => x.TotalCajas).ThenBy(x => x.Tipo, StringComparer.CurrentCultureIgnoreCase).ToList();

            reporte.Trm = TrmPorPeriodo(regs, agrupar, indice, n);
            reporte.HayFilasSinTrm = regs.Any(x => !x.Trm.HasValue);
            CalcularDestacados(reporte);
            CalcularAcumulado(reporte, todos, regs);
            CalcularEstacionalidad(reporte, regs);
            reporte.MesesUltimoAnio = regs.Where(x => x.Anio == reporte.AnioHasta).Select(x => x.Mes).Distinct().Count();
            return reporte;
        }

        /// <summary>Cajas e ingreso por periodo (año, sub-periodo).</summary>
        private static Dictionary<(int, int), Acum> Acumular(IEnumerable<Registro> regs, string agrupar, bool usd)
        {
            var d = new Dictionary<(int, int), Acum>();
            foreach (var x in regs)
            {
                var k = (x.Anio, SubPeriodo(agrupar, x.Mes));
                if (!d.TryGetValue(k, out var a)) { a = new Acum(); d[k] = a; }
                a.Cajas += x.Cajas;
                if (usd)
                {
                    if (!x.Trm.HasValue) continue;       // sin TRM: no entra al ingreso ni al precio en USD
                    a.Ingreso += x.ValorCop / x.Trm.Value;
                }
                else a.Ingreso += x.ValorCop;
                a.CajasConPrecio += x.Cajas;
                a.TieneIngreso = true;
            }
            return d;
        }

        private static decimal? PrecioDe(Acum a) { return a.TieneIngreso && a.CajasConPrecio > 0m ? a.Ingreso / a.CajasConPrecio : (decimal?)null; }

        private static decimal? Variacion(decimal? actual, decimal? previo)
        {
            return actual.HasValue && previo.HasValue && previo.Value != 0m ? actual.Value / previo.Value - 1m : (decimal?)null;
        }

        private static CjSerie ConstruirSerie(CjReporte reporte, string tipo, List<Registro> regs, List<Registro> previos,
            string agrupar, bool usd, Dictionary<(int, int), int> indice, int n, Dictionary<(int, int), Acum> totalPorPeriodo)
        {
            var s = new CjSerie
            {
                Tipo = tipo,
                Cajas = new decimal?[n], Ingreso = new decimal?[n], Precio = new decimal?[n], Participacion = new decimal?[n],
                VarCajas = new decimal?[n], VarIngreso = new decimal?[n], VarPrecio = new decimal?[n]
            };

            var actual = Acumular(regs, agrupar, usd);
            foreach (var kv in actual)
            {
                if (!indice.TryGetValue(kv.Key, out int i)) continue;
                s.Cajas[i] = kv.Value.Cajas;
                s.Ingreso[i] = kv.Value.TieneIngreso ? kv.Value.Ingreso : (decimal?)null;
                s.Precio[i] = PrecioDe(kv.Value);
                if (totalPorPeriodo.TryGetValue(kv.Key, out var tot) && tot.Cajas > 0m) s.Participacion[i] = kv.Value.Cajas / tot.Cajas;
            }

            foreach (var kv in Acumular(previos, agrupar, usd))
            {
                if (!indice.TryGetValue(kv.Key, out int i)) continue;
                var vc = Variacion(s.Cajas[i], kv.Value.Cajas);
                var vi = Variacion(s.Ingreso[i], kv.Value.TieneIngreso ? kv.Value.Ingreso : (decimal?)null);
                var vp = Variacion(s.Precio[i], PrecioDe(kv.Value));
                s.VarCajas[i] = vc; s.VarIngreso[i] = vi; s.VarPrecio[i] = vp;
                if (vc.HasValue || vi.HasValue || vp.HasValue) reporte.HayComparable = true;
            }

            var todo = new Acum();
            foreach (var a in actual.Values)
            {
                todo.Cajas += a.Cajas; todo.CajasConPrecio += a.CajasConPrecio; todo.Ingreso += a.Ingreso; todo.TieneIngreso |= a.TieneIngreso;
            }
            s.TotalCajas = todo.Cajas;
            s.TotalIngreso = todo.Ingreso;
            s.PrecioPromedio = PrecioDe(todo);
            return s;
        }

        /// <summary>TRM del periodo = promedio de las TRM mensuales (cada mes cuenta una vez, aunque tenga varios tipos).</summary>
        private static decimal?[] TrmPorPeriodo(List<Registro> regs, string agrupar, Dictionary<(int, int), int> indice, int n)
        {
            var res = new decimal?[n];
            var mensual = regs.Where(x => x.Trm.HasValue)
                .GroupBy(x => (x.Anio, x.Mes))
                .Select(g => new { g.Key.Anio, g.Key.Mes, Trm = g.Average(x => x.Trm.Value) });
            foreach (var g in mensual.GroupBy(m => (m.Anio, SubPeriodo(agrupar, m.Mes))))
                if (indice.TryGetValue(g.Key, out int i)) res[i] = g.Average(m => m.Trm);
            return res;
        }

        private static void CalcularDestacados(CjReporte r)
        {
            for (int i = r.Periodos.Count - 1; i >= 0; i--)
                if (r.Total.Cajas[i].HasValue) { r.IdxUltimo = i; break; }
            int u = r.IdxUltimo;
            if (u < 0) return;

            var lider = r.Series.Where(s => s.Participacion[u].HasValue).OrderByDescending(s => s.Participacion[u].Value).FirstOrDefault();
            if (lider != null) r.TipoLider = new CjDestacado { Tipo = lider.Tipo, Valor = lider.Participacion[u].Value };
        }

        /// <summary>Cajas del último año con dato (enero → último mes con dato) contra el mismo corte del año anterior. Usa todos los meses del año, no solo el rango.</summary>
        private static void CalcularAcumulado(CjReporte r, List<Registro> todos, List<Registro> regs)
        {
            int anio = regs.Max(x => x.Anio);
            int corte = regs.Where(x => x.Anio == anio).Max(x => x.Mes);
            decimal actual = todos.Where(x => x.Anio == anio && x.Mes <= corte).Sum(x => x.Cajas);
            var previoRegs = todos.Where(x => x.Anio == anio - 1 && x.Mes <= corte).ToList();
            decimal? previo = previoRegs.Count > 0 ? previoRegs.Sum(x => x.Cajas) : (decimal?)null;
            r.Acumulado = new CjAcumulado
            {
                Anio = anio, MesCorte = corte, Cajas = actual, CajasAnioAnterior = previo,
                Variacion = previo.HasValue && previo.Value != 0m ? actual / previo.Value - 1m : (decimal?)null
            };
        }

        /// <summary>Cajas por mes de cada año del rango (todos los tipos elegidos juntos): muestra la temporada alta y baja.</summary>
        private static void CalcularEstacionalidad(CjReporte r, List<Registro> regs)
        {
            r.Estacionalidad = regs.GroupBy(x => x.Anio).OrderBy(g => g.Key)
                .Select(g =>
                {
                    var meses = new decimal?[12];
                    foreach (var m in g.GroupBy(x => x.Mes)) meses[m.Key - 1] = m.Sum(x => x.Cajas);
                    return new CjAnioMeses { Anio = g.Key, Cajas = meses };
                }).ToList();
        }
    }
}
