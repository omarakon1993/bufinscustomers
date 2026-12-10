CREATE PROCEDURE [dbo].[sp_EliminarReporte]
    @Id INT
AS
BEGIN

    BEGIN TRY
        -- Validar que el reporte existe
        IF NOT EXISTS (SELECT 1 FROM dbo.Reportes WHERE Id = @Id)
        BEGIN
            RAISERROR('El reporte especificado no existe.', 16, 1)
            RETURN
        END

        -- Eliminar el reporte
        DELETE FROM dbo.Reportes WHERE Id = @Id

    END TRY
    BEGIN CATCH
        THROW
    END CATCH
END
GO
