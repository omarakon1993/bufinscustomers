CREATE PROCEDURE [dbo].[sp_RegistrarEmpresa]
    @EmpNombre NVARCHAR(100),
    @EmpNit NVARCHAR(20),
    @EmpDireccion NVARCHAR(200),
    @EmpTelefono NVARCHAR(20) = NULL,
    @EmpCorreo NVARCHAR(150) = NULL,
    @EmpAbreviatura VARCHAR(12) = NULL,
    @Registrado BIT OUTPUT,
    @Mensaje VARCHAR(100) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- Verificar que el NIT no exista
        IF EXISTS (SELECT 1 FROM Empresas WHERE EmpNit = @EmpNit)
        BEGIN
            SET @Registrado = 0;
            SET @Mensaje = 'El NIT ya existe en el sistema.';
            RETURN;
        END

        -- Insertar la nueva empresa
        INSERT INTO dbo.Empresas (EmpNombre, EmpNit, EmpDireccion, EmpTelefono, EmpCorreo, EmpAbreviatura)
        VALUES (@EmpNombre, @EmpNit, @EmpDireccion, @EmpTelefono, @EmpCorreo, @EmpAbreviatura);

        SET @Registrado = 1;
        SET @Mensaje = 'Empresa registrada correctamente.';
    END TRY
    BEGIN CATCH
        SET @Registrado = 0;
        SET @Mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO
