CREATE PROCEDURE [dbo].[sp_EditarReporte]
    @Id INT,
    @IdEmpresa INT,
    @Nombre VARCHAR(255),
    @AñoInicial VARCHAR(50) = NULL,
    @AñoFinal VARCHAR(50) = NULL,
    @Descripcion VARCHAR(500) = NULL,
    @EnlaceHTML VARCHAR(500)
AS
BEGIN

    BEGIN TRY
        -- Validar que el reporte existe
        IF NOT EXISTS (SELECT 1 FROM dbo.Reportes WHERE Id = @Id)
        BEGIN
            RAISERROR('El reporte especificado no existe.', 16, 1)
            RETURN
        END

        -- Validar que la empresa existe
        IF NOT EXISTS (SELECT 1 FROM dbo.Empresas WHERE EmpId = @IdEmpresa)
        BEGIN
            RAISERROR('La empresa especificada no existe.', 16, 1)
            RETURN
        END

        -- Validar que no existe otro reporte con el mismo nombre para la misma empresa
        IF EXISTS (SELECT 1 FROM dbo.Reportes WHERE IdEmpresa = @IdEmpresa AND Nombre = @Nombre AND Id != @Id)
        BEGIN
            RAISERROR('Ya existe otro reporte con ese nombre para esta empresa.', 16, 1)
            RETURN
        END

        -- Actualizar el reporte
        UPDATE dbo.Reportes
        SET
            IdEmpresa = @IdEmpresa,
            Nombre = @Nombre,
            AñoInicial = @AñoInicial,
            AñoFinal = @AñoFinal,
            Descripcion = @Descripcion,
            EnlaceHTML = @EnlaceHTML
        WHERE Id = @Id

    END TRY
    BEGIN CATCH
        THROW
    END CATCH
END
GO
