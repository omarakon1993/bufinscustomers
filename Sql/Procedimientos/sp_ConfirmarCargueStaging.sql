CREATE PROCEDURE dbo.sp_ConfirmarCargueStaging
    @IdLote               BIGINT,
    @IdHistorialGenerado  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- ────────────────────────────────────────────────────────────────────
        -- Bloque 1 · Guardas: el lote debe existir y estar en un estado confirmable
        -- ────────────────────────────────────────────────────────────────────
        DECLARE @Estado VARCHAR(20);
        SELECT @Estado = Estado FROM dbo.CarguesLotes WHERE IdLote = @IdLote;

        IF @Estado IS NULL
        BEGIN
            SELECT 0 AS CodMessage, N'El lote de cargue indicado no existe.' AS ErrorMessage;
            RETURN;
        END

        IF @Estado NOT IN ('ValidadoOk', 'ConAdvertencias')
        BEGIN
            SELECT 0 AS CodMessage, N'El lote no está en un estado confirmable (estado actual: ' + @Estado + N').' AS ErrorMessage;
            RETURN;
        END

        -- ────────────────────────────────────────────────────────────────────
        -- Bloque 2 · Por cada tabla Ini_x que tenga espejo Staging_Ini_x: INSERT...SELECT
        -- del lote, con la lista de columnas armada por intersección de esquemas.
        -- La lista de tablas es DINÁMICA (todas las Staging_Ini_* con su Ini_*): las
        -- hojas personalizadas por empresa (p. ej. Ini_HistPrecios_Churido) entran solas.
        -- Como todo se filtra por IdLote, un lote solo mueve las tablas que cargó.
        -- ────────────────────────────────────────────────────────────────────
        DECLARE @tablas TABLE (NombreIni SYSNAME);
        INSERT INTO @tablas (NombreIni)
        SELECT SUBSTRING(t.name, LEN('Staging_') + 1, 200)
        FROM sys.tables t
        WHERE t.schema_id = SCHEMA_ID('dbo')
          AND t.name LIKE 'Staging[_]Ini[_]%'
          AND OBJECT_ID('dbo.' + QUOTENAME(SUBSTRING(t.name, LEN('Staging_') + 1, 200)), 'U') IS NOT NULL;

        DECLARE @nombreIni SYSNAME, @nombreStaging SYSNAME, @cols NVARCHAR(MAX), @sql NVARCHAR(MAX);

        DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT NombreIni FROM @tablas ORDER BY NombreIni;
        OPEN cur;
        FETCH NEXT FROM cur INTO @nombreIni;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @nombreStaging = N'Staging_' + @nombreIni;
            SET @cols = NULL;

            -- FOR XML PATH + STUFF en vez de STRING_AGG (no disponible en SQL Server 2012).
            SELECT @cols = STUFF((
                SELECT ',' + QUOTENAME(ic.COLUMN_NAME)
                FROM INFORMATION_SCHEMA.COLUMNS ic
                WHERE ic.TABLE_NAME = @nombreIni
                  AND EXISTS (
                        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS sc
                        WHERE sc.TABLE_NAME = @nombreStaging AND sc.COLUMN_NAME = ic.COLUMN_NAME
                      )
                ORDER BY ic.ORDINAL_POSITION
                FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)'), 1, 1, '');

            IF @cols IS NOT NULL
            BEGIN
                SET @sql = N'INSERT INTO dbo.' + QUOTENAME(@nombreIni) + N' (' + @cols + N') ' +
                           N'SELECT ' + @cols + N' FROM dbo.' + QUOTENAME(@nombreStaging) + N' WHERE IdLote = @IdLoteParam;';
                EXEC sp_executesql @sql, N'@IdLoteParam BIGINT', @IdLoteParam = @IdLote;
            END

            FETCH NEXT FROM cur INTO @nombreIni;
        END
        CLOSE cur;
        DEALLOCATE cur;

        -- ────────────────────────────────────────────────────────────────────
        -- Bloque 3 · Marcar el lote como confirmado
        -- ────────────────────────────────────────────────────────────────────
        UPDATE dbo.CarguesLotes
        SET Estado = 'Confirmado',
            FechaConfirmacion = GETDATE(),
            IdHistorialGenerado = @IdHistorialGenerado
        WHERE IdLote = @IdLote;

        SELECT 1 AS CodMessage, NULL AS ErrorMessage;
    END TRY
    BEGIN CATCH
        SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
END
GO
