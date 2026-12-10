using bufinscustomers.Helpers;
using bufinscustomers.Models;
using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;

namespace bufinscustomers.Services
{
    public class EmpresaService : BaseService
    {
        /// <summary>
        /// Id de la empresa principal (Bufins) a la que se asocian por defecto los Super Admin.
        /// Prioridad: clave de sistema <c>EmpresaPrincipalId</c> → empresa llamada "Bufins"
        /// (o que empiece por "Bufins") → <c>null</c> si no se encuentra ninguna.
        /// </summary>
        public int? ObtenerIdEmpresaPrincipal()
        {
            try
            {
                var cfg = new ConfiguracionSistemaService().ObtenerValor("EmpresaPrincipalId");
                if (int.TryParse(cfg, out int idCfg) && idCfg > 0)
                    return idCfg;
            }
            catch { /* la clave puede no existir */ }

            try
            {
                using (var cn = new SqlConnection(CadenaConexion))
                using (var cmd = new SqlCommand(
                    @"SELECT TOP 1 EmpId FROM dbo.Empresas
                      WHERE EmpNombre = 'Bufins' OR EmpNombre LIKE 'Bufins%'
                      ORDER BY CASE WHEN EmpNombre = 'Bufins' THEN 0 ELSE 1 END, EmpId", cn))
                {
                    cn.Open();
                    var o = cmd.ExecuteScalar();
                    return (o != null && o != DBNull.Value) ? (int?)Convert.ToInt32(o) : null;
                }
            }
            catch { return null; }
        }

        public List<Empresas> ObtenerEmpresas()
        {
            List<Empresas> empresas = new List<Empresas>();

            Bd.Leer(CadenaConexion, ConsultasBase.Empresas,
                null,
                reader =>
                {
                    Empresas empresa = new Empresas();
                    empresa.Id = (int)reader["EmpId"];
                    empresa.Nombre = (string)reader["EmpNombre"];
                    empresa.Nit = (string)reader["EmpNit"];
                    empresa.Direccion = (string)reader["EmpDireccion"];
                    empresa.Telefono = reader["EmpTelefono"] != DBNull.Value ? (string)reader["EmpTelefono"] : string.Empty;
                    empresa.Correo = reader["EmpCorreo"] != DBNull.Value ? (string)reader["EmpCorreo"] : string.Empty;
                    try { empresa.Abreviatura = reader["EmpAbreviatura"] != DBNull.Value ? (string)reader["EmpAbreviatura"] : string.Empty; }
                    catch (IndexOutOfRangeException) { }
                    empresas.Add(empresa);
                });

            AsignarGrupoEmpresarial(empresas);
            AsignarPaginaWeb(empresas);
            AsignarLogo(empresas);

            return empresas.OrderBy(e => e.Id).ToList();
        }

        /// <summary>
        /// sp_ObtenerEmpresas no conoce la columna EmpPaginaWeb (Sql/019): se completa con una consulta inline
        /// separada. Si la columna aún no existe en esa BD, las empresas simplemente quedan sin página web.
        /// </summary>
        private void AsignarPaginaWeb(List<Empresas> empresas)
        {
            if (empresas.Count == 0) return;
            try
            {
                var webs = new Dictionary<int, string>();
                Bd.Leer(CadenaConexion, "SELECT EmpId, EmpPaginaWeb FROM dbo.Empresas WHERE EmpPaginaWeb IS NOT NULL",
                    r => webs[(int)r["EmpId"]] = (string)r["EmpPaginaWeb"]);
                foreach (var e in empresas)
                    if (webs.TryGetValue(e.Id, out var w)) e.PaginaWeb = w;
            }
            catch (SqlException ex) when (ex.Number == 207) { /* columna EmpPaginaWeb inexistente (BD sin Sql/019) */ }
        }

        /// <summary>Marca qué empresas tienen logo (tabla EmpresaLogos, Sql/036). Sin la tabla, ninguna lo tiene.</summary>
        private void AsignarLogo(List<Empresas> empresas)
        {
            if (empresas.Count == 0) return;
            var versiones = new EmpresaLogoService().ObtenerVersiones();
            foreach (var e in empresas)
                if (versiones.TryGetValue(e.Id, out var v)) e.LogoVersion = v;
        }

        /// <summary>
        /// Guarda la página web (ya validada/normalizada). Devuelve false si la columna aún no existe en la BD
        /// (Sql/019) para que el llamador avise en vez de dar por guardado un dato que no se almacenó.
        /// </summary>
        private bool GuardarPaginaWeb(int idEmpresa, string paginaWeb)
        {
            try
            {
                Bd.Ejecutar(CadenaConexion, "UPDATE dbo.Empresas SET EmpPaginaWeb = @w WHERE EmpId = @id",
                    new { w = string.IsNullOrWhiteSpace(paginaWeb) ? (object)DBNull.Value : paginaWeb, id = idEmpresa });
                return true;
            }
            catch (SqlException ex) when (ex.Number == 207) { return false; }
        }

        /// <summary>Id de la empresa recién creada (el SP no lo devuelve): la última con ese NIT y nombre.</summary>
        private int? BuscarIdEmpresa(string nit, string nombre)
        {
            using (var cn = new SqlConnection(CadenaConexion))
            using (var cmd = new SqlCommand("SELECT TOP 1 EmpId FROM dbo.Empresas WHERE EmpNit = @nit AND EmpNombre = @nombre ORDER BY EmpId DESC", cn))
            {
                cmd.Parameters.AddWithValue("@nit", nit ?? "");
                cmd.Parameters.AddWithValue("@nombre", nombre ?? "");
                cn.Open();
                var o = cmd.ExecuteScalar();
                return (o != null && o != DBNull.Value) ? (int?)Convert.ToInt32(o) : null;
            }
        }

        /// <summary>
        /// sp_ObtenerEmpresas no conoce la columna IdGrupoEmpresarial (agregada después a la
        /// tabla Empresas), así que el grupo se completa con una consulta inline separada
        /// en vez de modificar el stored procedure existente.
        /// </summary>
        private void AsignarGrupoEmpresarial(List<Empresas> empresas)
        {
            if (empresas.Count == 0) return;

            var grupos = new Dictionary<int, (int? IdGrupo, string NombreGrupo)>();

            Bd.Leer(CadenaConexion, @"SELECT e.EmpId AS Id, e.IdGrupoEmpresarial, g.Nombre AS NombreGrupo
                      FROM Empresas e
                      LEFT JOIN GruposEmpresariales g ON g.Id = e.IdGrupoEmpresarial",
                reader =>
                {
                    int id = (int)reader["Id"];
                    int? idGrupo = reader["IdGrupoEmpresarial"] == DBNull.Value ? (int?)null : (int)reader["IdGrupoEmpresarial"];
                    string nombreGrupo = reader["NombreGrupo"] == DBNull.Value ? null : (string)reader["NombreGrupo"];
                    grupos[id] = (idGrupo, nombreGrupo);
                });

            foreach (var empresa in empresas)
            {
                if (grupos.TryGetValue(empresa.Id, out var info))
                {
                    empresa.IdGrupoEmpresarial = info.IdGrupo;
                    empresa.NombreGrupoEmpresarial = info.NombreGrupo;
                }
            }
        }

        // Crear empresa
        public bool CrearEmpresa(Empresas empresa, out string mensaje, out string advertencia)
        {
            bool registrado = false;
            mensaje = "";
            advertencia = null;

            // Antes sp_RegistrarEmpresa: NIT único y alta en una sola transacción.
            try
            {
                string msg = "";
                registrado = Bd.EnTransaccion(CadenaConexion, tx =>
                {
                    if (tx.Escalar<int>(ComandosBase.EmpresaNitExiste, new { EmpNit = empresa.Nit }) > 0)
                    {
                        msg = "El NIT ya existe en el sistema.";
                        return false;
                    }
                    tx.Ejecutar(ComandosBase.EmpresaInsertar, new
                    {
                        EmpNombre = empresa.Nombre,
                        EmpNit = empresa.Nit,
                        EmpDireccion = empresa.Direccion,
                        EmpTelefono = string.IsNullOrWhiteSpace(empresa.Telefono) ? null : empresa.Telefono,
                        EmpCorreo = string.IsNullOrWhiteSpace(empresa.Correo) ? null : empresa.Correo,
                        EmpAbreviatura = string.IsNullOrWhiteSpace(empresa.Abreviatura) ? null : empresa.Abreviatura
                    });
                    msg = "Empresa registrada correctamente.";
                    return true;
                });
                mensaje = msg;
            }
            catch (Exception ex)
            {
                registrado = false;
                mensaje = MensajeErrorHelper.Crear(ex, "EmpresaService.CrearEmpresa");
            }

            if (registrado)
            {
                // El SP no devuelve el Id: se busca para poder guardar la página web (y para que la auditoría lo registre).
                int? id = BuscarIdEmpresa(empresa.Nit, empresa.Nombre);
                if (id.HasValue)
                {
                    empresa.Id = id.Value;
                    if (!string.IsNullOrWhiteSpace(empresa.PaginaWeb) && !GuardarPaginaWeb(id.Value, empresa.PaginaWeb))
                        advertencia = "WEB_SIN_COLUMNA";
                }
            }

            return registrado;
        }

        // Editar empresa
        public bool EditarEmpresa(Empresas empresa, out string mensaje, out string advertencia)
        {
            bool actualizado = false;
            mensaje = "";
            advertencia = null;

            // Antes sp_EditarEmpresa: existencia, NIT no repetido en otra empresa y actualización en una transacción.
            try
            {
                string msg = "";
                actualizado = Bd.EnTransaccion(CadenaConexion, tx =>
                {
                    if (tx.Escalar<int>(ComandosBase.EmpresaExiste, new { EmpId = empresa.Id }) == 0)
                    {
                        msg = "La empresa no existe.";
                        return false;
                    }
                    if (tx.Escalar<int>(ComandosBase.EmpresaNitEnOtra, new { EmpNit = empresa.Nit, EmpId = empresa.Id }) > 0)
                    {
                        msg = "El NIT ya está registrado en otra empresa.";
                        return false;
                    }
                    tx.Ejecutar(ComandosBase.EmpresaActualizar, new
                    {
                        EmpId = empresa.Id,
                        EmpNombre = empresa.Nombre,
                        EmpNit = empresa.Nit,
                        EmpDireccion = empresa.Direccion,
                        EmpTelefono = string.IsNullOrWhiteSpace(empresa.Telefono) ? null : empresa.Telefono,
                        EmpCorreo = string.IsNullOrWhiteSpace(empresa.Correo) ? null : empresa.Correo,
                        EmpAbreviatura = string.IsNullOrWhiteSpace(empresa.Abreviatura) ? null : empresa.Abreviatura
                    });
                    msg = "Empresa actualizada correctamente.";
                    return true;
                });
                mensaje = msg;
            }
            catch (Exception ex)
            {
                actualizado = false;
                mensaje = MensajeErrorHelper.Crear(ex, "EmpresaService.EditarEmpresa");
            }

            // Se guarda también vacío (borrar la web). Solo avisa si la columna no existe y había algo que guardar.
            if (actualizado && !GuardarPaginaWeb(empresa.Id, empresa.PaginaWeb) && !string.IsNullOrWhiteSpace(empresa.PaginaWeb))
                advertencia = "WEB_SIN_COLUMNA";

            return actualizado;
        }

        // Eliminar empresa
        public bool EliminarEmpresa(int idEmpresa)
        {
            // Antes sp_EliminarEmpresa (sin transacción): ahora empresa + reportes + auditoría de cargues van juntos o ninguno.
            // Antes fallaba con «conflicto con la FOREIGN KEY» en cuanto la empresa tenía configuración: se limpia primero lo que la referenciaba.
            int filas = Bd.EnTransaccion(CadenaConexion, tx =>
            {
                if (tx.Escalar<int>(ComandosBase.EmpresaIntegraciones, new { EmpId = idEmpresa }) > 0)
                    throw new InvalidOperationException("La empresa tiene integraciones de API. Elimínelas antes de eliminar la empresa.");
                foreach (var sql in ComandosBase.EmpresaLimpiezaPrevia)
                    tx.Ejecutar(sql, new { EmpId = idEmpresa });
                return tx.Ejecutar(ComandosBase.EmpresaEliminar, new { EmpId = idEmpresa })
                    + tx.Ejecutar(ComandosBase.EmpresaEliminarReportes, new { EmpId = idEmpresa })
                    + tx.Ejecutar(ComandosBase.EmpresaEliminarAuditoriaCargues, new { EmpId = idEmpresa });
            });
            bool eliminado = filas > 0;

            return eliminado;
        }
    }
}
