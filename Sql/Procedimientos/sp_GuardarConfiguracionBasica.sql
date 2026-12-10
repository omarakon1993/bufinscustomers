CREATE PROCEDURE [dbo].[sp_GuardarConfiguracionBasica]
    @IdEmpresa INT,
    @AnioEjecucion INT,
    @SignoCreditos NVARCHAR(10),
    @Moneda NVARCHAR(10),
    @Unidad NVARCHAR(20),
    @UsuarioModificacion INT,
    @Resultado BIT OUTPUT,
    @Mensaje NVARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @IdConfiguracion INT
        DECLARE @EsNuevo BIT = 0

        -- Verificar si ya existe configuración para esta empresa
        SELECT @IdConfiguracion = Id
        FROM ConfiguracionesEmpresas
        WHERE IdEmpresa = @IdEmpresa

        IF @IdConfiguracion IS NULL
        BEGIN
            -- INSERTAR nueva configuración
            INSERT INTO ConfiguracionesEmpresas (
                IdEmpresa,
                AnioEjecucion,
                SignoCreditos,
                Moneda,
                Unidad,
                FechaCreacion,
                UsuarioModificacion,
                FechaModificacion
            )
            VALUES (
                @IdEmpresa,
                @AnioEjecucion,
                @SignoCreditos,
                @Moneda,
                @Unidad,
                GETDATE(),
                @UsuarioModificacion,
                GETDATE()
            )

            SET @IdConfiguracion = SCOPE_IDENTITY()
            SET @EsNuevo = 1
            SET @Mensaje = 'Configuración creada exitosamente'
        END
        ELSE
        BEGIN
            -- ACTUALIZAR configuración existente
            UPDATE ConfiguracionesEmpresas
            SET
                AnioEjecucion = @AnioEjecucion,
                SignoCreditos = @SignoCreditos,
                Moneda = @Moneda,
                Unidad = @Unidad,
                UsuarioModificacion = @UsuarioModificacion,
                FechaModificacion = GETDATE()
            WHERE Id = @IdConfiguracion

            SET @Mensaje = 'Configuración actualizada exitosamente'
        END

        -- Si es nueva configuración, agregar valores por defecto
        IF @EsNuevo = 1
        BEGIN
            -- Insertar Categorías por defecto
            INSERT INTO ConfigCategorias (IdConfiguracion, NombreCategoria, Orden)
            VALUES
                (@IdConfiguracion, 'ACTIVO CORRIENTE', 1),
                (@IdConfiguracion, 'ACTIVO NO CORRIENTE', 2),
                (@IdConfiguracion, 'PASIVO CORRIENTE', 3),
                (@IdConfiguracion, 'PASIVO NO CORRIENTE', 4)

            -- Insertar Ajuste 1 por defecto
            INSERT INTO ConfigAjuste1 (IdConfiguracion, NombreAjuste, Orden)
            VALUES
                (@IdConfiguracion, 'Ebitda', 1),
                (@IdConfiguracion, 'No Ebitda', 2)

            -- Insertar Ajuste 2 por defecto
            INSERT INTO ConfigAjuste2 (IdConfiguracion, NombreAjuste, Orden)
            VALUES
                (@IdConfiguracion, 'GASTOS FIJOS', 1),
                (@IdConfiguracion, 'VARIABLES', 2),
                (@IdConfiguracion, 'OTROS GASTOS', 3)
        END

        SET @Resultado = 1
    END TRY
    BEGIN CATCH
        SET @Resultado = 0
        SET @Mensaje = 'Error: ' + ERROR_MESSAGE()
    END CATCH
END
GO
