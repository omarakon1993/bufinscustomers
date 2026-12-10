CREATE PROCEDURE dbo.sp_GuardarImagenUsuario
    @UsuarioId INT,
    @NombreImagen NVARCHAR(255),
    @TipoImagen NVARCHAR(50),
    @ImagenBase64 NVARCHAR(MAX)
AS
BEGIN
    IF EXISTS (SELECT 1 FROM UsuarioImagenes WHERE UsuarioId = @UsuarioId)
    BEGIN
        UPDATE UsuarioImagenes
        SET NombreImagen = @NombreImagen,
            TipoImagen = @TipoImagen,
            ImagenBase64 = @ImagenBase64,
            FechaCreacion = GETDATE()
        WHERE UsuarioId = @UsuarioId
    END
    ELSE
    BEGIN
        INSERT INTO UsuarioImagenes (UsuarioId, NombreImagen, TipoImagen, ImagenBase64)
        VALUES (@UsuarioId, @NombreImagen, @TipoImagen, @ImagenBase64)
    END
END
GO
