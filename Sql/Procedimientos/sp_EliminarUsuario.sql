CREATE PROCEDURE dbo.sp_EliminarUsuario
    @Id INT -- Parámetro para identificar al usuario a eliminar
AS
BEGIN
    SET NOCOUNT ON;

    -- Verifica si el usuario existe antes de intentar eliminarlo
    IF EXISTS (SELECT 1 FROM dbo.usuarios WHERE Id = @Id)
    BEGIN
        DELETE FROM dbo.usuarios
        WHERE Id = @Id;

        PRINT 'Usuario eliminado correctamente.';
    END
    ELSE
    BEGIN
        PRINT 'El usuario con el Id especificado no existe.';
    END
END;
GO
