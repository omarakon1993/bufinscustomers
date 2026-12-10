CREATE PROCEDURE [dbo].[sp_ActualizarOrdenConfiguracion]
    @Tipo NVARCHAR(50),
    @IdsOrdenados NVARCHAR(MAX),
    @Resultado BIT OUTPUT,
    @Mensaje NVARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- Crear tabla temporal para los IDs
        CREATE TABLE #TempOrden (Id INT, Orden INT)

        -- Parsear el string de IDs separados por coma
        DECLARE @Orden INT = 1
        DECLARE @Id INT
        DECLARE @Pos INT
        DECLARE @IdsTemp NVARCHAR(MAX) = @IdsOrdenados + ','

        WHILE CHARINDEX(',', @IdsTemp) > 0
        BEGIN
            SET @Pos = CHARINDEX(',', @IdsTemp)
            SET @Id = CAST(LEFT(@IdsTemp, @Pos - 1) AS INT)

            INSERT INTO #TempOrden (Id, Orden) VALUES (@Id, @Orden)

            SET @IdsTemp = SUBSTRING(@IdsTemp, @Pos + 1, LEN(@IdsTemp))
            SET @Orden = @Orden + 1
        END

        -- Actualizar el orden según el tipo
        IF @Tipo = 'Empresa'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigEmpresasConsolidar c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE IF @Tipo = 'Pais'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigPaises c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE IF @Tipo = 'Categoria'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigCategorias c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE IF @Tipo = 'Tipo'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigTipos c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE IF @Tipo = 'LineaNegocio'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigLineasNegocio c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE IF @Tipo = 'Ajuste1'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigAjuste1 c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE IF @Tipo = 'Ajuste2'
        BEGIN
            UPDATE c
            SET c.Orden = t.Orden
            FROM ConfigAjuste2 c
            INNER JOIN #TempOrden t ON c.Id = t.Id

            SET @Resultado = 1
            SET @Mensaje = 'Orden actualizado exitosamente'
        END
        ELSE
        BEGIN
            SET @Resultado = 0
            SET @Mensaje = 'Tipo de configuración no válido'
        END

        DROP TABLE #TempOrden
    END TRY
    BEGIN CATCH
        SET @Resultado = 0
        SET @Mensaje = 'Error: ' + ERROR_MESSAGE()

        IF OBJECT_ID('tempdb..#TempOrden') IS NOT NULL
            DROP TABLE #TempOrden
    END CATCH
END
GO
