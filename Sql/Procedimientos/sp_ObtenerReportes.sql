CREATE PROCEDURE [dbo].[sp_ObtenerReportes]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        R.Id,
        R.IdEmpresa,
        R.Nombre,
        R.AñoInicial,
        R.AñoFinal,
        R.Descripcion,
        R.EnlaceHTML,
        E.EmpNombre AS NombreEmpresa
    FROM
        dbo.Reportes R
        INNER JOIN dbo.Empresas E ON R.IdEmpresa = E.EmpId
    ORDER BY
        E.EmpNombre, R.Nombre
END
GO
