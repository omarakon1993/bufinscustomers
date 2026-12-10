/* ===================================================================================
   PASO 3 - COLUMNA Usuarios.LimiteConsultasIA
   Primero se reescribe sp_ObtenerUsuarios (era el unico objeto que la leia; el C# no la usa).
   =================================================================================== */
CREATE PROCEDURE [dbo].[sp_ObtenerUsuarios]
AS
BEGIN
    SELECT
        u.Id,
        u.Usuario,
        u.Clave,
        u.Nombre,
        u.Apellidos,
        u.Correo,
        u.Telefono,
        u.Admin,
        u.IdEmpresa,
        ui.ImagenBase64,
        ui.TipoImagen,
        ui.NombreImagen
    FROM Usuarios u
    LEFT JOIN UsuarioImagenes ui ON u.Id = ui.UsuarioId
    ORDER BY u.Id;
END
GO
