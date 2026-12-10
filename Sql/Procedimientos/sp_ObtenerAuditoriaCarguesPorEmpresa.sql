CREATE PROCEDURE [dbo].[sp_ObtenerAuditoriaCarguesPorEmpresa]
    @IdEmpresa INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        Id,
        FechaCargue,
        IdUsuario,
        Usuario,
        IdEmpresa,
        NombreEmpresa,
        NombreArchivo
    FROM dbo.AuditoriaCargues
    WHERE (@IdEmpresa IS NULL OR IdEmpresa = @IdEmpresa)
    ORDER BY FechaCargue DESC
END
GO
