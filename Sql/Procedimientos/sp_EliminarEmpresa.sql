CREATE PROCEDURE [dbo].[sp_EliminarEmpresa]
    @EmpId INT
AS
BEGIN

    --EXEC [dbo].[sp_EliminarEmpresa] 4

    DELETE FROM Empresas WHERE EmpId = @EmpId
    DELETE FROM Reportes WHERE IdEmpresa = @EmpId
    DELETE FROM AuditoriaCargues WHERE IdEmpresa = @EmpId
END
GO
