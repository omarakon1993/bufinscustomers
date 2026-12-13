using bufinscustomers.Models;
using bufinscustomers.Services;
using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using Xunit;

namespace Bufins.Pruebas
{
    /// <summary>
    /// Cálculo del Informe de cajas sin tocar la BD: se invoca el método privado que arma el reporte a partir de registros
    /// (los mismos de Ini_Cajas_Churido) y se comprueban precio ponderado, moneda, variaciones, acumulado y estacionalidad.
    /// </summary>
    public class InformeCajasServiceTests
    {
        private static readonly Type TRegistro = typeof(InformeCajasService).GetNestedType("Registro", BindingFlags.NonPublic);

        private static object Reg(string tipo, int anio, int mes, decimal cajas, decimal valorCop, decimal? trm, decimal und = 0m)
        {
            var o = Activator.CreateInstance(TRegistro);
            void Set(string campo, object v) => TRegistro.GetField(campo).SetValue(o, v);
            Set("Tipo", tipo); Set("Anio", anio); Set("Mes", mes); Set("Und", und); Set("Cajas", cajas); Set("ValorCop", valorCop); Set("Trm", trm);
            return o;
        }

        private static CjReporte Construir(FiltrosCajas f, params object[] registros)
        {
            var lista = (IList)Activator.CreateInstance(typeof(List<>).MakeGenericType(TRegistro));
            foreach (var r in registros) lista.Add(r);
            var m = typeof(InformeCajasService).GetMethod("ConstruirConRegistros", BindingFlags.NonPublic | BindingFlags.Instance);
            return (CjReporte)m.Invoke(new InformeCajasService(), new object[] { f, lista });
        }

        // 2024: ene (FT 100 cajas a 4.000.000 COP, TRM 4.000 → 1.000 USD; No FT 100 a 2.000.000, TRM 4.000 → 500 USD) y feb (FT 200 a 8.000.000, TRM 4.000)
        // 2025: ene (FT 150 a 7.500.000, TRM 5.000 → 1.500 USD; No FT 50 a 1.250.000, TRM 5.000 → 250 USD)
        private static object[] Datos() => new[]
        {
            Reg("FT", 2024, 1, 100m, 4_000_000m, 4000m), Reg("No FT", 2024, 1, 100m, 2_000_000m, 4000m),
            Reg("FT", 2024, 2, 200m, 8_000_000m, 4000m),
            Reg("FT", 2025, 1, 150m, 7_500_000m, 5000m), Reg("No FT", 2025, 1, 50m, 1_250_000m, 5000m)
        };

        private static FiltrosCajas Filtros(string agrupar, string moneda, int aD = 2024, int mD = 1, int aH = 2025, int mH = 12) =>
            new FiltrosCajas { AnioDesde = aD, MesDesde = mD, AnioHasta = aH, MesHasta = mH, Agrupar = agrupar, Moneda = moneda };

        [Fact]
        public void PorAnio_PrecioEsPonderadoPorCajas_EnUsd()
        {
            var r = Construir(Filtros("Anio", "USD"), Datos());
            Assert.Equal(new[] { 2024, 2025 }, r.Periodos.Select(p => p.Anio).ToArray());

            var total = r.Total;
            Assert.Equal(400m, total.Cajas[0]);                       // 100 + 100 + 200
            Assert.Equal(200m, total.Cajas[1]);                       // 150 + 50
            Assert.Equal(1000m + 500m + 2000m, total.Ingreso[0]);     // USD = COP / TRM
            Assert.Equal(3500m / 400m, total.Precio[0]);              // ponderado = ingreso / cajas
            Assert.Equal(1750m / 200m, total.Precio[1]);
        }

        [Fact]
        public void EnCop_PrecioEsValorSobreCajas()
        {
            var r = Construir(Filtros("Anio", "COP"), Datos());
            Assert.Equal("COP", r.Moneda);
            Assert.Equal(14_000_000m, r.Total.Ingreso[0]);
            Assert.Equal(14_000_000m / 400m, r.Total.Precio[0]);
        }

        [Fact]
        public void Variacion_ComparaContraLosMismosMesesDelAnioAnterior()
        {
            // Rango parcial: solo enero de 2025. Se compara contra enero de 2024 (200 cajas), no contra todo 2024 (400).
            var r = Construir(Filtros("Anio", "USD", 2025, 1, 2025, 1), Datos());
            Assert.Single(r.Periodos);
            Assert.True(r.HayComparable);
            Assert.Equal(200m / 200m - 1m, r.Total.VarCajas[0]);     // 200 vs 200 = 0 %
            var ft = r.Series.Single(s => s.Tipo == "FT");
            Assert.Equal(150m / 100m - 1m, ft.VarCajas[0]);          // +50 %
            // Precio FT: 1.500/150 = 10 vs 1.000/100 = 10 → 0 %
            Assert.Equal(0m, ft.VarPrecio[0]);
        }

        [Fact]
        public void SinAnioAnterior_NoHayComparable()
        {
            var r = Construir(Filtros("Anio", "USD", 2024, 1, 2024, 12), Datos());
            Assert.False(r.HayComparable);
            Assert.Null(r.Total.VarCajas[0]);
        }

        [Fact]
        public void Participacion_SumaUnoPorPeriodoYLiderEsElDeMasCajas()
        {
            var r = Construir(Filtros("Anio", "USD"), Datos());
            for (int i = 0; i < r.Periodos.Count; i++)
                Assert.Equal(1m, r.Series.Sum(s => s.Participacion[i] ?? 0m));
            Assert.Equal("FT", r.TipoLider.Tipo);                     // 2025: FT = 150 / 200
            Assert.Equal(0.75m, r.TipoLider.Valor);
            Assert.Equal("FT", r.Series[0].Tipo);                     // ordenadas por cajas del rango
        }

        [Fact]
        public void PorMes_YAcumuladoDelAnio()
        {
            var r = Construir(Filtros("Mes", "USD"), Datos());
            Assert.Equal(3, r.Periodos.Count);                        // ene-24, feb-24, ene-25
            Assert.Equal(1, r.Periodos[2].Sub);
            Assert.Equal(2025, r.Acumulado.Anio);
            Assert.Equal(1, r.Acumulado.MesCorte);
            Assert.Equal(200m, r.Acumulado.Cajas);
            Assert.Equal(200m, r.Acumulado.CajasAnioAnterior);        // solo enero de 2024
            Assert.Equal(0m, r.Acumulado.Variacion);
            Assert.Equal(4000m, r.Trm[0]);
            Assert.Equal(5000m, r.Trm[2]);
        }

        [Fact]
        public void PorSemestre_AgrupaLosMeses()
        {
            var r = Construir(Filtros("Semestre", "USD"), Datos());
            Assert.Equal(2, r.Periodos.Count);                        // S1 2024, S1 2025
            Assert.Equal(400m, r.Total.Cajas[0]);
            Assert.All(r.Periodos, p => Assert.Equal(1, p.Sub));
        }

        [Fact]
        public void EnUsd_FilaSinTrmCuentaEnCajasPeroNoEnPrecio()
        {
            var r = Construir(Filtros("Anio", "USD", 2024, 1, 2024, 12),
                Reg("FT", 2024, 1, 100m, 4_000_000m, 4000m), Reg("FT", 2024, 2, 100m, 9_000_000m, null));
            Assert.Equal(200m, r.Total.Cajas[0]);
            Assert.Equal(1000m, r.Total.Ingreso[0]);                  // la fila sin TRM no entra
            Assert.Equal(10m, r.Total.Precio[0]);                     // 1.000 USD / 100 cajas con precio
            Assert.True(r.HayFilasSinTrm);
        }

        [Fact]
        public void Estacionalidad_CajasPorMesYAnio_YFiltroDeTipos()
        {
            var f = Filtros("Anio", "USD");
            f.Tipos = new List<string> { "ft" };                      // sin distinguir mayúsculas
            var r = Construir(f, Datos());
            Assert.Single(r.Series);
            var a2024 = r.Estacionalidad.Single(e => e.Anio == 2024);
            Assert.Equal(100m, a2024.Cajas[0]);
            Assert.Equal(200m, a2024.Cajas[1]);
            Assert.Null(a2024.Cajas[2]);
        }

        [Fact]
        public void SinRegistrosEnElRango_EsSinDatos()
        {
            var r = Construir(Filtros("Anio", "USD", 2030, 1, 2030, 12), Datos());
            Assert.True(r.SinDatos);
        }
    }
}
