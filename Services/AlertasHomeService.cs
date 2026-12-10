using System;
using System.Collections.Generic;
using System.Linq;
using bufinscustomers.Helpers;
using bufinscustomers.Models;

namespace bufinscustomers.Services
{
    /// <summary>
    /// Alertas del Home. Antes las generaba <c>dbo.sp_ObtenerAlertasHome</c> (un bloque SQL por regla; en la BD no
    /// había ninguna regla cargada, así que siempre devolvía vacío). Ahora cada regla es una función de C# registrada
    /// en <see cref="Reglas"/>: recibe las empresas del alcance del usuario y devuelve sus hallazgos. Mismo esquema de
    /// hallazgo que antes (<see cref="AlertaHome"/>: severidad Error / Advertencia / Info, textos en ES y EN).
    /// Para agregar una alerta: escribir la regla (leer con <c>Bd</c>, nunca datos fuera de la empresa) y agregarla a la lista.
    /// </summary>
    public class AlertasHomeService : BaseService
    {
        /// <summary>Empresa dentro del alcance del usuario.</summary>
        public sealed class EmpresaAlcance
        {
            public int IdEmpresa { get; set; }
            public string Nombre { get; set; }
        }

        /// <summary>Una regla: (cadena de conexión, empresas del alcance) → hallazgos. Sin reglas, no hay consulta alguna.</summary>
        private static readonly List<Func<string, IReadOnlyList<EmpresaAlcance>, IEnumerable<AlertaHome>>> Reglas =
            new List<Func<string, IReadOnlyList<EmpresaAlcance>, IEnumerable<AlertaHome>>>();

        /// <param name="idsEmpresas">Empresas visibles para el usuario; <c>null</c> = todas (Super Admin).
        /// Lista vacía = ninguna (no se consulta).</param>
        public List<AlertaHome> Obtener(List<int> idsEmpresas)
        {
            var lista = new List<AlertaHome>();
            if (idsEmpresas != null && idsEmpresas.Count == 0) return lista;
            if (Reglas.Count == 0) return lista;

            var permitidas = idsEmpresas == null ? null : new HashSet<int>(idsEmpresas);
            IReadOnlyList<EmpresaAlcance> empresas = Bd.Lista(CadenaConexion,
                "SELECT EmpId, EmpNombre FROM dbo.Empresas", null,
                r => new EmpresaAlcance { IdEmpresa = Convert.ToInt32(r["EmpId"]), Nombre = r["EmpNombre"] == DBNull.Value ? null : r["EmpNombre"].ToString() })
                .Where(e => permitidas == null || permitidas.Contains(e.IdEmpresa)).ToList();

            var nombres = empresas.ToDictionary(e => e.IdEmpresa, e => e.Nombre);
            foreach (var regla in Reglas)
                foreach (var a in regla(CadenaConexion, empresas))
                {
                    if (!nombres.TryGetValue(a.IdEmpresa, out var nombre)) continue;   // solo empresas del alcance
                    a.NombreEmpresa = nombre;
                    lista.Add(a);
                }

            return lista
                .OrderBy(a => a.Severidad == "Error" ? 0 : a.Severidad == "Advertencia" ? 1 : 2)
                .ThenBy(a => a.NombreEmpresa, StringComparer.CurrentCultureIgnoreCase)
                .ThenBy(a => a.CodigoRegla, StringComparer.Ordinal)
                .ToList();
        }
    }
}
