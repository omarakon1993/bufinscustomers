using bufinscustomers.Helpers;
using bufinscustomers.Models;
using System;

namespace bufinscustomers.Services
{
    /// <summary>
    /// Servicio para operaciones relacionadas con usuarios
    /// </summary>
    public class UsuarioService : BaseService
    {
        /// <summary>
        /// Obtiene un usuario por su ID
        /// </summary>
        public Usuarios ObtenerUsuarioPorId(int id)
        {
            Usuarios usuario = null;

            using (SqlConnection connection = new SqlConnection(CadenaConexion))
            {
                string query = @"
                    SELECT
                        u.Id,
                        u.Usuario,
                        u.Clave,
                        u.Nombre,
                        u.Apellidos,
                        u.Correo,
                        u.Telefono,
                        u.Admin,
                        u.IdEmpresa
                    FROM Usuarios u
                    WHERE u.Id = @Id
                ";

                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    command.Parameters.AddWithValue("@Id", id);
                    connection.Open();

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (reader.Read())
                        {
                            usuario = new Usuarios
                            {
                                Id = Convert.ToInt32(reader["Id"]),
                                Usuario = Convert.ToString(reader["Usuario"]),
                                Clave = Convert.ToString(reader["Clave"]),
                                Nombre = Convert.ToString(reader["Nombre"]),
                                Apellidos = Convert.ToString(reader["Apellidos"]),
                                Correo = Convert.ToString(reader["Correo"]),
                                Telefono = reader["Telefono"] != DBNull.Value ? Convert.ToString(reader["Telefono"]) : null,
                                Admin = reader["Admin"] != DBNull.Value ? Convert.ToByte(reader["Admin"]) : (byte?)null,
                                IdEmpresa = reader["IdEmpresa"] != DBNull.Value ? Convert.ToInt32(reader["IdEmpresa"]) : (int?)null
                            };
                        }
                    }
                }
            }

            return usuario;
        }

        /// <summary>Alta de usuario (antes SP_RegistrarUsuario): correo o usuario únicos. Devuelve el Id nuevo (0 si no se registró).</summary>
        public bool Registrar(Usuarios u, out string mensaje, out int usuarioId)
        {
            string msg = "";
            int id = 0;
            bool ok = Bd.EnTransaccion(CadenaConexion, tx =>
            {
                string correo = (u.Correo ?? "").Trim();
                if (tx.Escalar<int>(ComandosBase.UsuarioExiste, new { Correo = correo, u.Usuario }) > 0)
                {
                    msg = "Usuario o correo ya existente";
                    return false;
                }
                tx.Ejecutar(ComandosBase.UsuarioInsertar, new
                {
                    u.Usuario, u.Clave, u.Nombre, u.Apellidos, Correo = correo, u.Telefono, u.Admin, u.IdEmpresa
                });
                id = tx.Escalar<int>(ComandosBase.UsuarioIdPorNombre, new { u.Usuario });
                msg = "Usuario registrado";
                return true;
            });
            mensaje = msg;
            usuarioId = id;
            return ok;
        }

        /// <summary>Edición de datos del usuario (antes SP_EditarUsuario).</summary>
        public void Editar(Usuarios u)
        {
            Bd.Ejecutar(CadenaConexion, ComandosBase.UsuarioEditar, new
            {
                u.Id, u.Nombre, u.Apellidos, u.Correo, u.Telefono, u.Admin, u.IdEmpresa, u.Usuario
            });
        }

        /// <summary>Elimina el usuario si existe (antes sp_EliminarUsuario) y su foto de perfil (la tabla no tiene FK, quedaba huérfana). Devuelve true si se borró el usuario.</summary>
        public bool Eliminar(int id)
        {
            return Bd.EnTransaccion(CadenaConexion, tx =>
            {
                tx.Ejecutar(ComandosBase.UsuarioEliminarImagen, new { Id = id });
                return tx.Ejecutar(ComandosBase.UsuarioEliminar, new { Id = id }) > 0;
            });
        }

        /// <summary>Guarda la clave ya hasheada (antes sp_CambiarClaveUsuario).</summary>
        public void CambiarClave(int idUsuario, string claveHasheada)
        {
            Bd.Ejecutar(CadenaConexion, ComandosBase.UsuarioCambiarClave, new { IdUsuario = idUsuario, NuevaClave = claveHasheada });
        }

        /// <summary>Crea o reemplaza la foto de perfil (antes sp_GuardarImagenUsuario).</summary>
        public void GuardarImagen(int usuarioId, string nombreImagen, string tipoImagen, string imagenBase64)
        {
            Bd.Ejecutar(CadenaConexion, ComandosBase.UsuarioGuardarImagen,
                new { UsuarioId = usuarioId, NombreImagen = nombreImagen, TipoImagen = tipoImagen, ImagenBase64 = imagenBase64 });
        }
    }
}
