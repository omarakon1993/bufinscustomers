using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using Xunit;

namespace Bufins.Pruebas
{
    /// <summary>
    /// Guardián de procedimientos almacenados. Solo lee archivos del repositorio: nunca abre una conexión.
    /// Las definiciones de los SP retirados están en la etiqueta git <c>sp-definiciones-archivo</c> (carpeta Sql/Procedimientos).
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
    }
}
