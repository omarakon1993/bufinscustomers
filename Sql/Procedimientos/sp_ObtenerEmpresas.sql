CREATE PROCEDURE [dbo].[sp_ObtenerEmpresas]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT EmpId,EmpNombre,EmpNit,EmpDireccion,EmpTelefono,EmpCorreo,EmpAbreviatura
    FROM dbo.Empresas
    ORDER BY EmpNombre ASC;
END;
GO
