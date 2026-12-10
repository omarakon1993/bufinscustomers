using bufinscustomers.Helpers;
using bufinscustomers.Models;
using System;
using System.Collections.Generic;
using System.Data;

namespace bufinscustomers.Services
{
    public class ReportesService : BaseService
    {
        public List<Reportes> ObtenerReportes()
        {
            List<Reportes> reportes = new List<Reportes>();

            Bd.Leer(CadenaConexion, ConsultasBase.Reportes,
                null,
                reader =>
                {
                    Reportes reporte = new Reportes();
                    reporte.Id = (int)reader["Id"];
                    reporte.IdEmpresa = (int)reader["IdEmpresa"];
                    reporte.Nombre = reader["Nombre"].ToString();
                    reporte.AnioInicial = reader["AñoInicial"]?.ToString();
                    reporte.AnioFinal = reader["AñoFinal"]?.ToString();
                    reporte.Descripcion = reader["Descripcion"]?.ToString();
                    reporte.EnlaceHTML = reader["EnlaceHTML"].ToString();
                    reporte.NombreEmpresa = reader["NombreEmpresa"]?.ToString();
                    reportes.Add(reporte);
                });

            return reportes;
        }

        // Crear reporte
        public bool CrearReporte(Reportes reporte, out string mensaje)
        {
            bool registrado = false;
            mensaje = "";

            // Antes sp_RegistrarReporte: la empresa existe y el nombre no se repite en ella.
            try
            {
                string msg = "";
                registrado = Bd.EnTransaccion(CadenaConexion, tx =>
                {
                    if (tx.Escalar<int>(ComandosBase.ReporteEmpresaExiste, new { reporte.IdEmpresa }) == 0)
                    {
                        msg = "La empresa especificada no existe.";
                        return false;
                    }
                    if (tx.Escalar<int>(ComandosBase.ReporteNombreExiste, new { reporte.IdEmpresa, reporte.Nombre }) > 0)
                    {
                        msg = "Ya existe un reporte con ese nombre para esta empresa.";
                        return false;
                    }
                    tx.Ejecutar(ComandosBase.ReporteInsertar, new
                    {
                        reporte.IdEmpresa, reporte.Nombre,
                        AnioInicial = reporte.AnioInicial, AnioFinal = reporte.AnioFinal,
                        reporte.Descripcion, reporte.EnlaceHTML
                    });
                    msg = "Reporte registrado correctamente.";
                    return true;
                });
                mensaje = msg;
            }
            catch (Exception ex)
            {
                registrado = false;
                mensaje = "Error al registrar el reporte: " + MensajeErrorHelper.Crear(ex, "ReportesService.CrearReporte");
            }

            return registrado;
        }

        // Editar reporte
        public bool EditarReporte(Reportes reporte)
        {
            // Antes sp_EditarReporte: las reglas lanzaban error (el texto llega tal cual al llamador).
            bool actualizado = Bd.EnTransaccion(CadenaConexion, tx =>
            {
                if (tx.Escalar<int>(ComandosBase.ReporteExiste, new { reporte.Id }) == 0)
                    throw new InvalidOperationException("El reporte especificado no existe.");
                if (tx.Escalar<int>(ComandosBase.ReporteEmpresaExiste, new { reporte.IdEmpresa }) == 0)
                    throw new InvalidOperationException("La empresa especificada no existe.");
                if (tx.Escalar<int>(ComandosBase.ReporteNombreEnOtro, new { reporte.IdEmpresa, reporte.Nombre, reporte.Id }) > 0)
                    throw new InvalidOperationException("Ya existe otro reporte con ese nombre para esta empresa.");
                return tx.Ejecutar(ComandosBase.ReporteActualizar, new
                {
                    reporte.Id, reporte.IdEmpresa, reporte.Nombre,
                    AnioInicial = reporte.AnioInicial, AnioFinal = reporte.AnioFinal,
                    reporte.Descripcion, reporte.EnlaceHTML
                }) > 0;
            });

            return actualizado;
        }

        // Eliminar reporte
        public bool EliminarReporte(int idReporte)
        {
            // Antes sp_EliminarReporte.
            bool eliminado = Bd.EnTransaccion(CadenaConexion, tx =>
            {
                if (tx.Escalar<int>(ComandosBase.ReporteExiste, new { Id = idReporte }) == 0)
                    throw new InvalidOperationException("El reporte especificado no existe.");
                return tx.Ejecutar(ComandosBase.ReporteEliminar, new { Id = idReporte }) > 0;
            });

            return eliminado;
        }

        // Obtener empresas para el dropdown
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
                    empresas.Add(empresa);
                });

            return empresas;
        }
    }
}
