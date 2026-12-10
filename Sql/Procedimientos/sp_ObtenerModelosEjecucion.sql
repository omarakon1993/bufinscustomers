CREATE PROCEDURE [dbo].[sp_ObtenerModelosEjecucion]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        Id,
        Nombre,
        NombreSP,
        Descripcion,
        Icono,
        Orden
    FROM [dbo].[ModelosEjecucion]
    WHERE Activo = 1
    ORDER BY Orden ASC;
END
GO
