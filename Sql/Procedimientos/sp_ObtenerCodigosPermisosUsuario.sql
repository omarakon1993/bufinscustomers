CREATE PROCEDURE dbo.[sp_ObtenerCodigosPermisosUsuario]
    @IdUsuario INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT mo.Codigo
    FROM MenuOpciones mo
    INNER JOIN UsuarioMenuPermisos ump ON mo.Id = ump.IdMenuOpcion
    WHERE ump.IdUsuario = @IdUsuario
      AND mo.Activo = 1
      AND mo.SoloSuperAdmin = 0;
END
GO
