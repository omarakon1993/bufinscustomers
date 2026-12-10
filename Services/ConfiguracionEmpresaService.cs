using bufinscustomers.Helpers;
using bufinscustomers.Models;
using System;
using System.Collections.Generic;
using System.Data;

namespace bufinscustomers.Services
{
    /// <summary>
    /// Servicio para gestionar configuraciones empresariales
    /// Maneja todas las operaciones CRUD de configuraciones y sus detalles
    /// </summary>
    public class ConfiguracionEmpresaService : BaseService
    {
        #region M�todos Principales

        /// <summary>
        /// Obtiene la configuraci�n completa de una empresa por su IdEmpresa
        /// Incluye todas las listas de detalle (empresas, pa�ses, categor�as, etc.)
        /// </summary>
        public ConfiguracionEmpresa ObtenerConfiguracionPorEmpresa(int idEmpresa)
        {
            ConfiguracionEmpresa configuracion = null;

            using (SqlConnection connection = new SqlConnection(CadenaConexion))
            {
                using (SqlCommand command = new SqlCommand(ConsultasBase.ConfiguracionPorEmpresa, connection))
                {
                    command.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
                    connection.Open();

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        // Resultado 1: Configuraci�n principal
                        if (reader.Read())
                        {
                            configuracion = new ConfiguracionEmpresa
                            {
                                Id = Convert.ToInt32(reader["Id"]),
                                IdEmpresa = Convert.ToInt32(reader["IdEmpresa"]),
                                AnioEjecucion = Convert.ToInt32(reader["AnioEjecucion"]),
                                SignoCreditos = reader["SignoCreditos"]?.ToString() ?? string.Empty,
                                Moneda = reader["Moneda"]?.ToString() ?? "CO$",
                                Unidad = reader["Unidad"]?.ToString() ?? "MILES",
                                FechaCreacion = Convert.ToDateTime(reader["FechaCreacion"]),
                                FechaModificacion = reader["FechaModificacion"] != DBNull.Value 
                                    ? Convert.ToDateTime(reader["FechaModificacion"]) 
                                    : (DateTime?)null,
                                UsuarioModificacion = reader["UsuarioModificacion"] != DBNull.Value 
                                    ? Convert.ToInt32(reader["UsuarioModificacion"]) 
                                    : (int?)null,
                                NombreEmpresa = reader["NombreEmpresa"]?.ToString()
                            };
                        }

                        if (configuracion == null)
                            return null;

                        // Resultado 2: Empresas a consolidar
                        if (reader.NextResult())
                        {
                            configuracion.EmpresasConsolidar = new List<ConfigEmpresaConsolidar>();
                            while (reader.Read())
                            {
                                configuracion.EmpresasConsolidar.Add(new ConfigEmpresaConsolidar
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreEmpresa = reader["NombreEmpresa"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 3: Pa�ses
                        if (reader.NextResult())
                        {
                            configuracion.Paises = new List<ConfigPais>();
                            while (reader.Read())
                            {
                                configuracion.Paises.Add(new ConfigPais
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombrePais = reader["NombrePais"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 4: Categor�as
                        if (reader.NextResult())
                        {
                            configuracion.Categorias = new List<ConfigCategoria>();
                            while (reader.Read())
                            {
                                configuracion.Categorias.Add(new ConfigCategoria
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreCategoria = reader["NombreCategoria"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 5: Tipos
                        if (reader.NextResult())
                        {
                            configuracion.Tipos = new List<ConfigTipo>();
                            while (reader.Read())
                            {
                                configuracion.Tipos.Add(new ConfigTipo
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreTipo = reader["NombreTipo"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 6: L�neas de negocio
                        if (reader.NextResult())
                        {
                            configuracion.LineasNegocio = new List<ConfigLineaNegocio>();
                            while (reader.Read())
                            {
                                configuracion.LineasNegocio.Add(new ConfigLineaNegocio
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreLinea = reader["NombreLinea"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 7: Ajuste 1
                        if (reader.NextResult())
                        {
                            configuracion.Ajuste1 = new List<ConfigAjuste1>();
                            while (reader.Read())
                            {
                                configuracion.Ajuste1.Add(new ConfigAjuste1
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreAjuste = reader["NombreAjuste"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 8: Ajuste 2
                        if (reader.NextResult())
                        {
                            configuracion.Ajuste2 = new List<ConfigAjuste2>();
                            while (reader.Read())
                            {
                                configuracion.Ajuste2.Add(new ConfigAjuste2
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreAjuste = reader["NombreAjuste"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }

                        // Resultado 9: Años históricos
                        if (reader.NextResult())
                        {
                            configuracion.AnosHistoricos = new List<ConfigAnoHistorico>();
                            while (reader.Read())
                            {
                                configuracion.AnosHistoricos.Add(new ConfigAnoHistorico
                                {
                                    Id = Convert.ToInt32(reader["Id"]),
                                    IdConfiguracion = Convert.ToInt32(reader["IdConfiguracion"]),
                                    NombreAno = reader["NombreAno"]?.ToString(),
                                    Orden = Convert.ToInt32(reader["Orden"])
                                });
                            }
                        }
                    }
                }
            }

            return configuracion;
        }

        /// <summary>
        /// Guarda o actualiza la configuraci�n b�sica de una empresa
        /// </summary>
        public bool GuardarConfiguracionBasica(ConfiguracionEmpresa config, int idUsuario, out string mensaje)
        {
            bool resultado = false;
            mensaje = string.Empty;
            try
            {
                string msg = string.Empty;
                resultado = Bd.EnTransaccion(CadenaConexion, tx => GuardarConfiguracionBasica(tx, config, idUsuario, out msg));
                mensaje = msg;
            }
            catch (Exception ex)
            {
                resultado = false;
                mensaje = "Error: " + MensajeErrorHelper.Crear(ex, "ConfiguracionEmpresaService.GuardarConfiguracionBasica");
            }
            return resultado;
        }

        #endregion

        #region M�todos para Items de Configuraci�n

        /// <summary>
        /// Agrega un �tem a una lista de configuraci�n
        /// </summary>
        public bool AgregarItemConfiguracion(string tipo, int idConfiguracion, string valor, out string mensaje, out int idInsertado)
        {
            bool resultado = false;
            mensaje = string.Empty;
            idInsertado = 0;
            try
            {
                string msg = string.Empty; int id = 0;
                resultado = Bd.EnTransaccion(CadenaConexion, tx => AgregarItemConfiguracion(tx, tipo, idConfiguracion, valor, out msg, out id));
                mensaje = msg;
                idInsertado = id;
            }
            catch (Exception ex)
            {
                resultado = false;
                mensaje = "Error: " + MensajeErrorHelper.Crear(ex, "ConfiguracionEmpresaService.AgregarItemConfiguracion");
            }
            return resultado;
        }

        /// <summary>
        /// Elimina un �tem de una lista de configuraci�n
        /// </summary>
        public bool EliminarItemConfiguracion(string tipo, int id, out string mensaje)
        {
            bool resultado = false;
            mensaje = string.Empty;

            // Antes sp_EliminarItemConfiguracion.
            try
            {
                if (!ComandosBase.ListasConfig.TryGetValue(tipo ?? "", out var lista))
                {
                    mensaje = "Tipo de configuración no válido";
                    return false;
                }
                Bd.Ejecutar(CadenaConexion, lista.Eliminar, new { Id = id });
                resultado = true;
                mensaje = lista.MsgEliminado;
            }
            catch (Exception ex)
            {
                resultado = false;
                mensaje = "Error: " + MensajeErrorHelper.Crear(ex, "ConfiguracionEmpresaService.EliminarItemConfiguracion");
            }
            return resultado;
        }

        /// <summary>
        /// Actualiza el orden de los �tems en una lista
        /// </summary>
        public bool ActualizarOrdenConfiguracion(string tipo, string idsOrdenados, out string mensaje)
        {
            bool resultado = false;
            mensaje = string.Empty;

            // Antes sp_ActualizarOrdenConfiguracion: «1,2,3» → Orden 1,2,3. Todo o nada.
            try
            {
                if (!ComandosBase.ListasConfig.TryGetValue(tipo ?? "", out var lista) || !lista.Ordenable)
                {
                    mensaje = "Tipo de configuración no válido";
                    return false;
                }
                var ids = new List<int>();
                foreach (var parte in ((idsOrdenados ?? "") + ",").Split(','))
                {
                    if (!int.TryParse(parte, System.Globalization.NumberStyles.Integer, System.Globalization.CultureInfo.InvariantCulture, out int idItem))
                    {
                        if (parte.Length == 0) continue; // coma final
                        throw new FormatException("La lista de ids contiene un valor que no es numérico.");
                    }
                    ids.Add(idItem);
                }
                Bd.EnTransaccion(CadenaConexion, tx =>
                {
                    int orden = 1;
                    foreach (int idItem in ids)
                        tx.Ejecutar(lista.ActualizarOrden, new { Id = idItem, Orden = orden++ });
                    return true;
                });
                resultado = true;
                mensaje = "Orden actualizado exitosamente";
            }
            catch (Exception ex)
            {
                resultado = false;
                mensaje = "Error: " + MensajeErrorHelper.Crear(ex, "ConfiguracionEmpresaService.ActualizarOrdenConfiguracion");
            }
            return resultado;
        }

        /// <summary>Guardar configuración básica dentro de una transacción ya abierta (la usa también el cierre de año). Lanza si falla.</summary>
        public bool GuardarConfiguracionBasica(Bd.Tx tx, ConfiguracionEmpresa config, int idUsuario, out string mensaje)
        {
            var p = new
            {
                config.IdEmpresa, config.AnioEjecucion, SignoCreditos = config.SignoCreditos ?? string.Empty,
                config.Moneda, config.Unidad, UsuarioModificacion = idUsuario
            };
            int? idConfig = tx.Escalar<int?>(ComandosBase.ConfigIdPorEmpresa, new { config.IdEmpresa });
            if (idConfig == null)
            {
                int nuevo = tx.Escalar<int>(ComandosBase.ConfigInsertar, p);
                // Valores por defecto de una configuración nueva.
                tx.Ejecutar(ComandosBase.ConfigCategoriasPorDefecto, new { Id = nuevo });
                tx.Ejecutar(ComandosBase.ConfigAjuste1PorDefecto, new { Id = nuevo });
                tx.Ejecutar(ComandosBase.ConfigAjuste2PorDefecto, new { Id = nuevo });
                mensaje = "Configuración creada exitosamente";
            }
            else
            {
                tx.Ejecutar(ComandosBase.ConfigActualizar, new
                {
                    Id = idConfig.Value, config.AnioEjecucion, SignoCreditos = config.SignoCreditos ?? string.Empty,
                    config.Moneda, config.Unidad, UsuarioModificacion = idUsuario
                });
                mensaje = "Configuración actualizada exitosamente";
            }
            return true;
        }

        /// <summary>Agregar un ítem a una lista dentro de una transacción ya abierta. Tipo inválido → false; fallo de BD → lanza.</summary>
        public bool AgregarItemConfiguracion(Bd.Tx tx, string tipo, int idConfiguracion, string valor, out string mensaje, out int idInsertado)
        {
            idInsertado = 0;
            if (!ComandosBase.ListasConfig.TryGetValue(tipo ?? "", out var lista))
            {
                mensaje = "Tipo de configuración no válido";
                return false;
            }
            int maxOrden = tx.Escalar<int>(lista.MaxOrden, new { IdConfiguracion = idConfiguracion });
            idInsertado = tx.Escalar<int>(lista.Insertar, new { IdConfiguracion = idConfiguracion, Valor = valor, Orden = maxOrden + 1 });
            mensaje = lista.MsgAgregado;
            return true;
        }

        #endregion

        public int? ObtenerAnioEjecucion(int idConfiguracion)
        {
            using (SqlConnection cn = new SqlConnection(CadenaConexion))
            using (SqlCommand cmd = new SqlCommand(
                "SELECT AnioEjecucion FROM ConfiguracionesEmpresas WHERE Id = @Id", cn))
            {
                cmd.Parameters.AddWithValue("@Id", idConfiguracion);
                cn.Open();
                var result = cmd.ExecuteScalar();
                return result != null && result != DBNull.Value ? (int?)Convert.ToInt32(result) : null;
            }
        }

        #region M�todos de Utilidad

        /// <summary>
        /// Obtiene lista de empresas disponibles para el dropdown
        /// </summary>
        public List<Empresas> ObtenerEmpresas()
        {
            List<Empresas> empresas = new List<Empresas>();

            Bd.Leer(CadenaConexion, ConsultasBase.Empresas,
                null,
                reader => empresas.Add(new Empresas
                    {
                        Id = Convert.ToInt32(reader["EmpId"]),
                        Nombre = reader["EmpNombre"]?.ToString()
                    }));

            return empresas;
        }

        #endregion
    }
}
