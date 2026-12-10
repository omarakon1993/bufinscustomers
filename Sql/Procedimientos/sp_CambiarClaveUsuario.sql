CREATE PROCEDURE dbo.sp_CambiarClaveUsuario
    @IdUsuario INT,
    @NuevaClave NVARCHAR(256)
AS
BEGIN
    UPDATE Usuarios
    SET Clave = @NuevaClave
    WHERE Id = @IdUsuario;
END
GO
