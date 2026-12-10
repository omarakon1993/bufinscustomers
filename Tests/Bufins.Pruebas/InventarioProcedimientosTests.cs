using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using Xunit;

namespace Bufins.Pruebas
{
    /// <summary>
    /// Guardián del inventario de procedimientos almacenados (Sql/Procedimientos). Solo lee archivos del repositorio:
    /// nunca abre una conexión. Sirve para la migración de SP a código: mientras un SP siga en uso debe tener su
    /// definición respaldada, y cada respaldo debe corresponder a su nombre.
    /// </summary>
    public class InventarioProcedimientosTests
    {
        private static readonly string[] CarpetasCodigo = { "Controllers", "Services", "Helpers", "Api", "Infra", "Filters", "Permisos", "Models" };

        private static string RaizRepo()
        {
            var dir = new DirectoryInfo(AppContext.BaseDirectory);
            while (dir != null && !File.Exists(Path.Combine(dir.FullName, "bufinscustomers.csproj"))) dir = dir.Parent;
            Assert.NotNull(dir);
            return dir.FullName;
        }

        private static string[] Respaldados() =>
            Directory.GetFiles(Path.Combine(RaizRepo(), "Sql", "Procedimientos"), "*.sql")
                .Select(f => Path.GetFileNameWithoutExtension(f))
                .Where(n => !n.StartsWith("Retirar_", StringComparison.OrdinalIgnoreCase))
                .ToArray();

        [Fact]
        public void TodoSpUsadoEnElCodigoTieneSuDefinicionRespaldada()
        {
            var raiz = RaizRepo();
            var respaldados = new HashSet<string>(Respaldados(), StringComparer.OrdinalIgnoreCase);
            var usados = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
            var literal = new Regex(@"""(?:dbo\.)?(sp_[A-Za-z0-9_]+)""", RegexOptions.IgnoreCase);
            foreach (var carpeta in CarpetasCodigo)
            {
                var ruta = Path.Combine(raiz, carpeta);
                if (!Directory.Exists(ruta)) continue;
                foreach (var f in Directory.GetFiles(ruta, "*.cs", SearchOption.AllDirectories))
                    foreach (Match m in literal.Matches(File.ReadAllText(f))) usados.Add(m.Groups[1].Value);
            }
            var faltan = usados.Where(n => !respaldados.Contains(n)).ToList();
            Assert.True(faltan.Count == 0, "SP usados en el código sin definición en Sql/Procedimientos: " + string.Join(", ", faltan));
        }

        /// <summary>SP ya migrados a código: el código no debe volver a llamarlos (siguen en la BD hasta la fase de retiro).</summary>
        private static readonly string[] Migrados =
        {
            "sp_ObtenerAlertasHome", "sp_ObtenerAuditoriaCarguesPorEmpresa", "sp_ObtenerCodigosPermisosUsuario",
            "sp_ObtenerConfiguracionPorEmpresa", "sp_ObtenerEmpresas", "sp_ObtenerMenuUsuario", "sp_ObtenerModelosEjecucion",
            "sp_ObtenerOpcionesMenuUsuarioConEstado", "sp_ObtenerReportes", "sp_ObtenerUsuarios",
            // Fase 2 (2026-12-09)
            "sp_RegistrarEmpresa", "sp_EditarEmpresa", "sp_EliminarEmpresa", "sp_RegistrarReporte", "sp_EditarReporte", "sp_EliminarReporte",
            "SP_RegistrarUsuario", "SP_EditarUsuario", "sp_EliminarUsuario", "sp_CambiarClaveUsuario", "sp_GuardarImagenUsuario",
            // Fase 3 (2026-12-09)
            "sp_GuardarConfiguracionBasica", "sp_AgregarItemConfiguracion", "sp_EliminarItemConfiguracion", "sp_ActualizarOrdenConfiguracion", "sp_InicializarSupuestosBalancePpto",
            // Fase 4 (2026-12-09)
            "SP_ValidarPlantillaInicial"
        };

        /// <summary>Fase 5: el código solo puede llamar a los sp_Modelo* y a los 2 SP de staging (paridad Excel↔API). Todo lo demás vive en C#.</summary>
        [Fact]
        public void ElCodigoSoloLlamaALosSpPermitidos()
        {
            var raiz = RaizRepo();
            var permitidos = new HashSet<string>(new[] { "sp_ValidarCargueStaging", "sp_ConfirmarCargueStaging" }, StringComparer.OrdinalIgnoreCase);
            var literal = new Regex(@"""(?:dbo\.)?((?:sp|usp)_[A-Za-z0-9_]+)""", RegexOptions.IgnoreCase);
            var indebidos = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var carpeta in CarpetasCodigo)
            {
                var ruta = Path.Combine(raiz, carpeta);
                if (!Directory.Exists(ruta)) continue;
                foreach (var f in Directory.GetFiles(ruta, "*.cs", SearchOption.AllDirectories))
                    foreach (Match m in literal.Matches(File.ReadAllText(f)))
                    {
                        var n = m.Groups[1].Value;
                        if (n.StartsWith("sp_Modelo", StringComparison.OrdinalIgnoreCase) || permitidos.Contains(n)) continue;
                        indebidos.Add(n + " en " + Path.GetFileName(f));
                    }
            }
            Assert.True(indebidos.Count == 0, "Llamadas a SP fuera de la lista permitida (usar Helpers/Bd.cs y ComandosBase/ConsultasBase): " + string.Join(", ", indebidos));
        }

        [Fact]
        public void LosSpMigradosYaNoSeUsanEnElCodigo()
        {
            var raiz = RaizRepo();
            var usados = new List<string>();
            foreach (var carpeta in CarpetasCodigo)
            {
                var ruta = Path.Combine(raiz, carpeta);
                if (!Directory.Exists(ruta)) continue;
                foreach (var f in Directory.GetFiles(ruta, "*.cs", SearchOption.AllDirectories))
                {
                    var texto = File.ReadAllText(f);
                    foreach (var n in Migrados)
                        if (Regex.IsMatch(texto, @"""(?:dbo\.)?" + n + @"""", RegexOptions.IgnoreCase)) usados.Add(n + " en " + Path.GetFileName(f));
                }
            }
            Assert.True(usados.Count == 0, "SP migrados que el código volvió a usar: " + string.Join("; ", usados));
        }

        [Fact]
        public void CadaRespaldoDefineElProcedimientoDeSuNombre()
        {
            var raiz = RaizRepo();
            var malos = new List<string>();
            foreach (var n in Respaldados())
            {
                var sql = File.ReadAllText(Path.Combine(raiz, "Sql", "Procedimientos", n + ".sql"));
                var m = Regex.Match(sql, @"CREATE\s+PROC(?:EDURE)?\s+(?:\[?dbo\]?\.)?\[?([A-Za-z0-9_]+)\]?", RegexOptions.IgnoreCase);
                if (!m.Success || !string.Equals(m.Groups[1].Value, n, StringComparison.OrdinalIgnoreCase)) malos.Add(n);
            }
            Assert.True(malos.Count == 0, "Respaldos que no coinciden con su nombre: " + string.Join(", ", malos));
        }

        [Fact]
        public void ElMapaListaTodosLosRespaldos()
        {
            var readme = File.ReadAllText(Path.Combine(RaizRepo(), "Sql", "Procedimientos", "README.md"));
            var sinFila = Respaldados().Where(n => !readme.Contains("`" + n + "`")).ToList();
            Assert.True(sinFila.Count == 0, "Respaldos sin fila en el README: " + string.Join(", ", sinFila));
        }
    }
}
