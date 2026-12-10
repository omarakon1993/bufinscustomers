CREATE PROCEDURE [dbo].[sp_RegistrarReporte]
    @IdEmpresa INT,
    @Nombre VARCHAR(255),
    @AñoInicial VARCHAR(50) = NULL,
    @AñoFinal VARCHAR(50) = NULL,
    @Descripcion VARCHAR(500) = NULL,
    @EnlaceHTML VARCHAR(500),
    @Registrado BIT OUTPUT,
    @Mensaje VARCHAR(100) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- Validar que la empresa existe
        IF NOT EXISTS (SELECT 1 FROM dbo.Empresas WHERE EmpId = @IdEmpresa)
        BEGIN
            SET @Registrado = 0
            SET @Mensaje = 'La empresa especificada no existe.'
            RETURN
        END

        -- Validar que no existe un reporte con el mismo nombre para la misma empresa
        IF EXISTS (SELECT 1 FROM dbo.Reportes WHERE IdEmpresa = @IdEmpresa AND Nombre = @Nombre)
        BEGIN
            SET @Registrado = 0
            SET @Mensaje = 'Ya existe un reporte con ese nombre para esta empresa.'
            RETURN
        END

        -- Insertar el nuevo reporte
        INSERT INTO dbo.Reportes (IdEmpresa, Nombre, AñoInicial, AñoFinal, Descripcion, EnlaceHTML)
        VALUES (@IdEmpresa, @Nombre, @AñoInicial, @AñoFinal, @Descripcion, @EnlaceHTML)

        SET @Registrado = 1
        SET @Mensaje = 'Reporte registrado correctamente.'

    END TRY
    BEGIN CATCH
        SET @Registrado = 0
        SET @Mensaje = 'Error al registrar el reporte: ' + ERROR_MESSAGE()
    END CATCH
END
GO
