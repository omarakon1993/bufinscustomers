CREATE PROCEDURE [dbo].[sp_ValidarCargueStaging_Backup]
    @IdLote BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        DECLARE @IdEmpresa INT, @Anio INT, @Modo TINYINT, @IdEscenario TINYINT;

        SELECT @IdEmpresa = IdEmpresa, @Anio = Anio, @Modo = Modo, @IdEscenario = IdEscenario
        FROM dbo.CarguesLotes WHERE IdLote = @IdLote;

        IF @IdEmpresa IS NULL
        BEGIN
            SELECT 0 AS CodMessage, N'El lote de cargue indicado no existe.' AS ErrorMessage;
            RETURN;
        END

        BEGIN TRANSACTION;

        -- Idempotente: permite revalidar sin duplicar hallazgos.
        DELETE FROM dbo.CarguesLotesErrores WHERE IdLote = @IdLote;

        ------------------------------------------------
        ----------- BLOQUE 1 - PAIS_INCONSISTENTE ------
        ------------------------------------------------

        IF EXISTS (
            SELECT 1
            FROM (  SELECT Pais, IdLote FROM dbo.Staging_Ini_BalancePrueba
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_CteYnoCte
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PYG
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PYGDetalladoConAjuste
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PresupuestoBalance
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PptoPYG
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PptoPYGConAjuste) L (Pais, IdLote)
            WHERE L.IdLote = @IdLote AND NULLIF(LTRIM(RTRIM(L.Pais)), '') IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM dbo.Paises p WHERE LTRIM(RTRIM(p.Nombre)) = LTRIM(RTRIM(L.Pais)) COLLATE DATABASE_DEFAULT))

        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, NULL, NULL, NULL, N'Pais', 'Error', 'PAIS_INCONSISTENTE',
                    N'País inconsistente', N'Inconsistent country',
                    N'El archivo contiene países que no coinciden con los registrados en la tabla de países. Verifique que estén escritos igual.',
                    N'The file contains countries that do not match the registered countries list. Check they are spelled the same way.');
        END

        ------------------------------------------------
        ---------- BLOQUE 2 - PAIS_VACIO ---------------
        ------------------------------------------------

        -- Una sola advertencia si alguna fila del lote trae el país vacío o nulo.
        IF EXISTS (
            SELECT 1
            FROM (  SELECT Pais, IdLote FROM dbo.Staging_Ini_BalancePrueba
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_CteYnoCte
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PYG
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PYGDetalladoConAjuste
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PresupuestoBalance
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PptoPYG
                    UNION ALL
                    SELECT Pais, IdLote FROM dbo.Staging_Ini_PptoPYGConAjuste) L (Pais, IdLote)
            WHERE L.IdLote = @IdLote AND NULLIF(LTRIM(RTRIM(L.Pais)), '') IS NULL)

        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, NULL, NULL, NULL, N'Pais', 'Advertencia', 'PAIS_VACIO',
                    N'País vacío', N'Empty country',
                    N'El archivo contiene filas con el país vacío o sin valor. Verifique que todas las filas tengan país.',
                    N'The file contains rows with an empty or missing country. Check that every row has a country.');
        END

        ------------------------------------------------
        ----- BLOQUE 3 - DIFERENCIA_UNIDAD_MEDIDA ------
        ------------------------------------------------

        -- Ingresos del lote que entra (staging). EXISTS y no JOIN: un mapeo duplicado inflaría el SUM.
        DECLARE @IngresosLote DECIMAL(38,4) = (
            SELECT SUM(ISNULL(s.NuevoSaldo, 0) * -1)
            FROM dbo.Staging_Ini_PYG s
            WHERE s.IdLote = @IdLote
              AND EXISTS (SELECT 1 FROM dbo.Rel_PYG r WHERE r.CuentaPUC_Calc = s.Cuenta AND r.Descripcion = 'Ingresos' AND r.Tabla = 'Z_PYGDetallado'));

        IF @IngresosLote IS NOT NULL
        BEGIN
            -- Cuántos años distintos hay ya guardados para la empresa/escenario.
            -- Si solo existe un año, no hay base de comparación válida y NO se alerta.
            DECLARE @AniosGuardados INT = (
                SELECT COUNT(DISTINCT TRY_CAST(i.Año AS INT))
                FROM dbo.Ini_PYG i
                WHERE i.IdEmpresa_Log = @IdEmpresa AND ISNULL(i.IdEscenario,1) = @IdEscenario
                  AND TRY_CAST(i.Año AS INT) IS NOT NULL
                  AND EXISTS (SELECT 1 FROM dbo.Rel_PYG r WHERE r.CuentaPUC_Calc = i.Cuenta AND r.Descripcion = 'Ingresos' AND r.Tabla = 'Z_PYGDetallado'));

            IF @AniosGuardados > 1
            BEGIN
            -- Ingresos ya guardados en la tabla real, por año (se excluye el año que se está cargando).
            ;WITH IngresosReales AS (
                SELECT TRY_CAST(i.Año AS INT) AS Anio, SUM(ISNULL(i.NuevoSaldo, 0) * -1) AS TotalIngresos
                FROM dbo.Ini_PYG i
                WHERE i.IdEmpresa_Log = @IdEmpresa AND ISNULL(i.IdEscenario,1) = @IdEscenario
                  AND TRY_CAST(i.Año AS INT) IS NOT NULL AND TRY_CAST(i.Año AS INT) <> @Anio
                  AND EXISTS (SELECT 1 FROM dbo.Rel_PYG r WHERE r.CuentaPUC_Calc = i.Cuenta AND r.Descripcion = 'Ingresos' AND r.Tabla = 'Z_PYGDetallado')
                GROUP BY TRY_CAST(i.Año AS INT)),
            Variacion AS (
                SELECT TOP (1) v.Anio, CAST(ABS((@IngresosLote - v.TotalIngresos) * 100.0 / ABS(v.TotalIngresos)) AS DECIMAL(18,2)) AS Pct
                FROM IngresosReales v
                WHERE ISNULL(v.TotalIngresos, 0) <> 0
                ORDER BY ABS(v.Anio - @Anio))   -- se compara contra el año guardado más cercano
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            SELECT @IdLote, N'Z_PYGDetallado', N'Ini_PYG', NULL, NULL, 'Advertencia', 'DIFERENCIA_UNIDAD_MEDIDA',
                   N'Posible diferencia de unidad de medida', N'Possible unit-of-measure difference',
                   N'Los ingresos del año ' + CAST(@Anio AS NVARCHAR(4)) + N' varían ' + CAST(Pct AS NVARCHAR(30)) + N'% frente al año ' + CAST(Anio AS NVARCHAR(4)) + N' ya guardado — revise si cambió la unidad de medida (pesos vs. miles/millones).',
                   N'Revenue for year ' + CAST(@Anio AS NVARCHAR(4)) + N' varies ' + CAST(Pct AS NVARCHAR(30)) + N'% from the already-saved year ' + CAST(Anio AS NVARCHAR(4)) + N' — check whether the measurement unit changed (pesos vs. thousands/millions).'
            FROM Variacion WHERE Pct > 1000.00;
            END
        END

        ------------------------------------------------
        ------ BLOQUE 4 - ANIO_PPTO_INCONSISTENTE ------
        ------------------------------------------------

        -- El presupuesto sólo puede venir con el año de ejecución configurado para la empresa.
        DECLARE @AnioEjecucion INT, @AniosPpto NVARCHAR(MAX);

        SELECT @AnioEjecucion = TRY_CAST(c.AnioEjecucion AS INT)
        FROM dbo.ConfiguracionesEmpresas c
        WHERE c.IdEmpresa = @IdEmpresa;

        IF @AnioEjecucion IS NOT NULL
        BEGIN
            SELECT @AniosPpto = STUFF((
                SELECT N', ' + A.Anio
                FROM (
                    SELECT DISTINCT LTRIM(RTRIM(CAST(L.[Año] AS NVARCHAR(20)))) AS Anio
                    FROM (  SELECT [Año], IdLote FROM dbo.Staging_Ini_PptoPYG
                            UNION ALL
                            SELECT [Año], IdLote FROM dbo.Staging_Ini_PptoPYGConAjuste) L ([Año], IdLote)
                    WHERE L.IdLote = @IdLote
                      AND NULLIF(LTRIM(RTRIM(CAST(L.[Año] AS NVARCHAR(20)))), '') IS NOT NULL
                      AND ISNULL(TRY_CAST(L.[Año] AS INT), -1) <> @AnioEjecucion
                ) A
                ORDER BY A.Anio
                FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, '');

            IF @AniosPpto IS NOT NULL
            BEGIN
                INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
                VALUES (@IdLote, NULL, NULL, NULL, N'Año', 'Error', 'ANIO_PPTO_INCONSISTENTE',
                        N'Año de presupuesto inconsistente', N'Inconsistent budget year',
                        N'El año de ejecución de la empresa es ' + CAST(@AnioEjecucion AS NVARCHAR(4)) +
                        N', pero el presupuesto contiene el año ' + @AniosPpto +
                        N'. El presupuesto sólo se puede cargar para el año de ejecución (' + CAST(@AnioEjecucion AS NVARCHAR(4)) + N').',
                        N'The company execution year is ' + CAST(@AnioEjecucion AS NVARCHAR(4)) +
                        N', but the budget contains year ' + @AniosPpto +
                        N'. The budget can only be loaded for the execution year (' + CAST(@AnioEjecucion AS NVARCHAR(4)) + N').');
            END
        END

        ------------------------------------------------
        --------- BLOQUE 5 - ACPA_VACIO ---------------
        ------------------------------------------------

        -- La columna AcPa es obligatoria en Corrientes y No Corrientes.
        IF EXISTS (
            SELECT 1
            FROM dbo.Staging_Ini_CteYnoCte s
            WHERE s.IdLote = @IdLote
              AND NULLIF(LTRIM(RTRIM(
                    REPLACE(REPLACE(REPLACE(REPLACE(
                        CAST(s.AcPa AS NVARCHAR(100)),
                        NCHAR(160), N' '), CHAR(9), N' '), CHAR(13), N' '), CHAR(10), N' ')
                  )), N'') IS NULL)
        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, N'Z_CteYnoCte', N'Ini_CteYnoCte', NULL, N'AcPa', 'Error', 'ACPA_VACIO',
                    N'AcPa vacío', N'Empty AcPa',
                    N'El archivo contiene filas con la columna AcPa nula o vacía. Verifique que todas las filas tengan AcPa diligenciada.',
                    N'The file contains rows with a null or empty AcPa column. Check that every row has AcPa filled in.');
        END

        ------------------------------------------------
        ---- BLOQUE 6 - ECUACION_CONTABLE_BALANCE ------
        ------------------------------------------------

        -- Por cada combinación Año-Mes del lote se valida la ecuación contable del balance:
        --   SUM(NuevoSaldo) de las cuentas cuyo nombre es EXACTAMENTE '1','2','3','4','5','6','7' = 0
        -- Se cuenta en cuántas combinaciones (año/mes) la suma NO da cero.
        -- Se redondea a 2 decimales para evitar ruido por 'money'/decimales.
        DECLARE @MesesDescuadrados INT = (
            SELECT COUNT(*)
            FROM (
                SELECT s.[Año], s.[Mes]
                FROM dbo.Staging_Ini_BalancePrueba s
                WHERE s.IdLote = @IdLote
                  AND LTRIM(RTRIM(s.Cuenta)) IN ('1','2','3','4','5','6','7')
                GROUP BY s.[Año], s.[Mes]
                HAVING ROUND(SUM(ISNULL(s.NuevoSaldo, 0)), 2) <> 0 ) M);

        IF @MesesDescuadrados > 0
        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, N'Z_BalancePrueba', N'Ini_BalancePrueba', NULL, NULL, 'Error', 'ECUACION_CONTABLE_BALANCE',
                    N'Ecuación contable del balance', N'Accounting balance equation',
                    N'Se encontraron ' + CAST(@MesesDescuadrados AS NVARCHAR(10)) +
                    N' combinación(es) Año-Mes donde la ecuación contable del balance es diferente a cero. Revise las cifras del balance de prueba en esos periodos.',
                    N'Found ' + CAST(@MesesDescuadrados AS NVARCHAR(10)) +
                    N' Year-Month combination(s) where the accounting balance equation is different from zero. Check the trial balance figures for those periods.');
        END

        ------------------------------------------------
        ------- BLOQUE 7 - CUENTA_LONGITUD_INVALIDA ----
        ------------------------------------------------

        -- Una sola alerta (Error) si alguna tabla staging del lote trae cuentas con 8 o más caracteres.
        IF EXISTS (
            SELECT 1
            FROM (  SELECT Cuenta, IdLote FROM dbo.Staging_Ini_BalancePrueba
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_CteYnoCte
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_EjecPCH
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_PCH
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_PYG
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_PYGDetalladoConAjuste
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_PresupuestoBalance
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_PptoPYG
                    UNION ALL
                    SELECT Cuenta, IdLote FROM dbo.Staging_Ini_PptoPYGConAjuste) L (Cuenta, IdLote)
            WHERE L.IdLote = @IdLote
              AND LEN(LTRIM(RTRIM(L.Cuenta))) >= 8)

        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, NULL, NULL, NULL, N'Cuenta', 'Error', 'CUENTA_LONGITUD_INVALIDA',
                    N'Cuentas con longitud no permitida', N'Accounts with invalid length',
                    N'El archivo contiene cuentas con 8 o más caracteres de longitud. Verifique que las cuentas tengan el número de dígitos permitido.',
                    N'The file contains accounts with 8 or more characters in length. Check that the accounts have the allowed number of digits.');
        END

        ------------------------------------------------
        --- BLOQUE 8 - LINEANEGOCIO_OBLIGATORIA --------
        ------------------------------------------------

        -- En las cuentas que empiezan por '41', la línea de negocio es obligatoria.
        IF EXISTS (
            SELECT 1
            FROM (  SELECT Cuenta, LineaNegocio, IdLote FROM dbo.Staging_Ini_PYG
                    UNION ALL
                    SELECT Cuenta, LineaNegocio, IdLote FROM dbo.Staging_Ini_PYGDetalladoConAjuste
                    UNION ALL
                    SELECT Cuenta, LineaNegocio, IdLote FROM dbo.Staging_Ini_PptoPYG
                    UNION ALL
                    SELECT Cuenta, LineaNegocio, IdLote FROM dbo.Staging_Ini_PptoPYGConAjuste) L (Cuenta, LineaNegocio, IdLote)
            WHERE L.IdLote = @IdLote
              AND LEFT(LTRIM(L.Cuenta), 2) = '41'
              AND NULLIF(LTRIM(RTRIM(CAST(L.LineaNegocio AS NVARCHAR(200)))), '') IS NULL)

        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, NULL, NULL, NULL, N'LineaNegocio', 'Error', 'LINEANEGOCIO_OBLIGATORIA',
                    N'Línea de negocio obligatoria', N'Line of business required',
                    N'El archivo contiene cuentas que empiezan por 41 sin la línea de negocio. Este dato es obligatorio para esas cuentas.',
                    N'The file contains accounts starting with 41 missing the line of business. This value is required for those accounts.');
        END

        ------------------------------------------------
        --- BLOQUE 9 - TIPO_INCOMPLETO_POR_PERIODO -----
        ------------------------------------------------

        -- Si para una combinación Año-Mes al menos una fila (cuenta 41) trae Tipo, entonces
        -- TODAS las filas (cuenta 41) de ese Año-Mes deben traer Tipo. Se alerta si hay periodos mixtos.
        IF EXISTS (
            SELECT 1
            FROM (  SELECT Cuenta, [Año], [Mes], Tipo, IdLote FROM dbo.Staging_Ini_PYG
                    UNION ALL
                    SELECT Cuenta, [Año], [Mes], Tipo, IdLote FROM dbo.Staging_Ini_PYGDetalladoConAjuste
                    UNION ALL
                    SELECT Cuenta, [Año], [Mes], Tipo, IdLote FROM dbo.Staging_Ini_PptoPYG
                    UNION ALL
                                    SELECT Cuenta, [Año], [Mes], Tipo, IdLote FROM dbo.Staging_Ini_PptoPYGConAjuste) L (Cuenta, [Año], [Mes], Tipo, IdLote)
                    WHERE L.IdLote = @IdLote
                      AND LEFT(LTRIM(L.Cuenta), 2) = '41'
                      AND LEFT(LTRIM(L.Cuenta), 4) <> '4175'   -- Excepción: se excluyen las cuentas que inician por 4175
                    GROUP BY L.[Año], L.[Mes]
            HAVING COUNT(NULLIF(LTRIM(RTRIM(CAST(L.Tipo AS NVARCHAR(200)))), '')) > 0        -- al menos un Tipo con dato
               AND COUNT(NULLIF(LTRIM(RTRIM(CAST(L.Tipo AS NVARCHAR(200)))), '')) < COUNT(*))  -- pero no todas tienen Tipo

        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, NULL, NULL, NULL, N'Tipo', 'Error', 'TIPO_INCOMPLETO_POR_PERIODO',
                    N'Tipo incompleto por periodo', N'Incomplete type by period',
                    N'Para una combinación Año-Mes, si al menos una fila tiene tipo o línea de venta, todas las filas de ese Año-Mes deben tenerlo. Se encontraron periodos donde unas filas tienen tipo y otras no.',
                    N'For an Year-Month combination, if at least one row has a type or sales line, every row in that Year-Month must have it. Periods were found where some rows have a type and others do not.');
        END

        ------------------------------------------------
        ------ BLOQUE 10 - ANIO_O_MES_VACIO ------------
        ------------------------------------------------

        -- Ninguna tabla staging puede tener filas sin Año o sin Mes.
        -- Se recorren dinámicamente todas las tablas Staging_Ini_* que tengan ambas columnas.
        -- Se registra EN QUÉ tabla/hoja (nombre amigable) hay vacíos.
        DECLARE @TablasConVacios TABLE (TablaStaging SYSNAME);
        DECLARE @sql NVARCHAR(MAX) = N'';

        SELECT @sql = @sql +
            CASE WHEN @sql = N'' THEN N'' ELSE N' UNION ALL ' END +
            N'SELECT ' + QUOTENAME(t.name, '''') +
            N' WHERE EXISTS (SELECT 1 FROM ' + QUOTENAME(s.name) + N'.' + QUOTENAME(t.name) +
            N' WHERE IdLote = @IdLote' +
            N' AND (NULLIF(LTRIM(RTRIM(CAST([Año] AS NVARCHAR(50)))), '''') IS NULL' +
            N'      OR NULLIF(LTRIM(RTRIM(CAST([Mes] AS NVARCHAR(50)))), '''') IS NULL))'
        FROM sys.tables t
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        WHERE t.name LIKE 'Staging_Ini_%'
          AND t.name NOT IN ('Staging_Ini_EjecPCH', 'Staging_Ini_PCH')  -- Z_EjecPCH y Z_PCH: año/mes opcional
          AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = N'Año')
          AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = N'Mes');

        IF @sql <> N''
        BEGIN
            INSERT INTO @TablasConVacios (TablaStaging)
            EXEC sp_executesql @sql, N'@IdLote BIGINT', @IdLote = @IdLote;
        END

        IF EXISTS (SELECT 1 FROM @TablasConVacios)
        BEGIN
            -- Nombre amigable de la hoja: Staging_Ini_PYG -> Ini_PYG -> NombreHoja (CargueHojas).
            DECLARE @Hojas NVARCHAR(MAX);

            SELECT @Hojas = STUFF((
                SELECT N', ' + ISNULL(h.NombreHoja, REPLACE(v.TablaStaging, N'Staging_', N''))
                FROM @TablasConVacios v
                LEFT JOIN dbo.CargueHojas h ON h.TablaIni = REPLACE(v.TablaStaging, N'Staging_', N'')
                ORDER BY ISNULL(h.NombreHoja, REPLACE(v.TablaStaging, N'Staging_', N''))
                FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, '');

            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, @Hojas, NULL, NULL, N'Año/Mes', 'Error', 'ANIO_O_MES_VACIO',
                    N'Año o mes vacío', N'Empty year or month',
                    N'Se encontraron filas sin año o sin mes en la(s) hoja(s): ' + @Hojas + N'. Verifique que todas las filas tengan año y mes diligenciados.',
                    N'Rows with a missing year or month were found in sheet(s): ' + @Hojas + N'. Check that every row has year and month filled in.');
        END

        ------------------------------------------------
        ----- BLOQUE 11 - MOVIMIENTOS_DESCUADRADOS -----
        ------------------------------------------------

        -- Por cada fila de BalancePrueba y CteYnoCte (cuentas que inician por 1..7) se valida:
        --   ROUND(SaldoAnterior + Debito - Credito - NuevoSaldo, 0) = 0
        -- Si es distinto de cero la fila está mal. Se cuenta cuántas filas incumplen.
        DECLARE @FilasDescuadradas INT = (
            SELECT COUNT(*)
            FROM (  SELECT Cuenta, SaldoAnterior, Debito, Credito, NuevoSaldo, IdLote FROM dbo.Staging_Ini_BalancePrueba
                    UNION ALL
                    SELECT Cuenta, SaldoAnterior, Debito, Credito, NuevoSaldo, IdLote FROM dbo.Staging_Ini_CteYnoCte) L
            WHERE L.IdLote = @IdLote
              AND LEFT(LTRIM(L.Cuenta), 1) IN ('1','2','3','4','5','6','7')
              AND ROUND(ISNULL(L.SaldoAnterior,0) + ISNULL(L.Debito,0) - ISNULL(L.Credito,0) - ISNULL(L.NuevoSaldo,0), 0) <> 0);

        IF @FilasDescuadradas > 0
        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, NULL, NULL, NULL, N'NuevoSaldo', 'Error', 'MOVIMIENTOS_DESCUADRADOS',
                    N'Movimientos de BalancePrueba y CteYnoCte descuadrados', N'BalancePrueba and CteYnoCte movements out of balance',
                    N'Se encontraron ' + CAST(@FilasDescuadradas AS NVARCHAR(10)) +
                    N' fila(s) en BalancePrueba y CteYnoCte donde SaldoAnterior + Débito - Crédito no es igual al Nuevo Saldo. Revise los movimientos de esas cuentas.',
                    N'Found ' + CAST(@FilasDescuadradas AS NVARCHAR(10)) +
                    N' row(s) in BalancePrueba and CteYnoCte where SaldoAnterior + Debit - Credit does not equal NuevoSaldo. Check the movements for those accounts.');
        END


        ------------------------------------------------
        -- BLOQUE 12 - RESULTADO_EJERCICIO_ENERO --------
        ------------------------------------------------

        -- En BalancePrueba, para el mes de enero de cada año, la cuenta '36' con
        -- descripción 'Resultado del ejercicio' siempre debe ser cero (NuevoSaldo).
        -- Se cuentan cuántas filas incumplen (NuevoSaldo distinto de cero).
        DECLARE @ResultadoEneroErr INT = (
            SELECT COUNT(*)
            FROM dbo.Staging_Ini_BalancePrueba s
            WHERE s.IdLote = @IdLote
              AND TRY_CAST(s.Mes AS INT) = 1
              AND LTRIM(RTRIM(s.Cuenta)) = '36'
              AND LTRIM(RTRIM(s.Descripcion)) = 'Resultado del ejercicio' COLLATE DATABASE_DEFAULT
              AND ROUND(ISNULL(s.NuevoSaldo, 0), 2) <> 0);

        IF @ResultadoEneroErr > 0
        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, N'Z_BalancePrueba', N'Ini_BalancePrueba', NULL, N'NuevoSaldo', 'Error', 'RESULTADO_EJERCICIO_ENERO',
                    N'Resultado del ejercicio en enero', N'Period result in January',
                    N'Se encontraron ' + CAST(@ResultadoEneroErr AS NVARCHAR(10)) +
                    N' fila(s) en enero con la cuenta 36 ''Resultado del ejercicio'' diferente a cero. En enero de cada año esta cuenta siempre debe ser cero.',
                    N'Found ' + CAST(@ResultadoEneroErr AS NVARCHAR(10)) +
                    N' row(s) in January with account 36 ''Resultado del ejercicio'' different from zero. In January of each year this account must always be zero.');
        END


        ------------------------------------------------
        ------- BLOQUE 13 - EMPRESA_DISTINTA -----------
        ------------------------------------------------

        -- La información no puede pertenecer a una empresa distinta a la del lote.
        -- Se compara la columna Empresa de todas las tablas Staging_Ini_* (que la tengan)
        -- contra el NombreEmpresa configurado para el lote. Si alguna fila trae una empresa
        -- distinta (y no vacía), se marca Error y NO se permite el cargue.
        DECLARE @NombreEmpresaLote NVARCHAR(200) = (
            SELECT NombreEmpresa FROM dbo.CarguesLotes WHERE IdLote = @IdLote);

        IF NULLIF(LTRIM(RTRIM(@NombreEmpresaLote)), N'') IS NOT NULL
        BEGIN
            DECLARE @HayEmpresaDistinta BIT = 0;
            DECLARE @sqlEmp NVARCHAR(MAX) = N'';

            SELECT @sqlEmp = @sqlEmp +
                CASE WHEN @sqlEmp = N'' THEN N'' ELSE N' UNION ALL ' END +
                N'SELECT 1 FROM ' + QUOTENAME(s.name) + N'.' + QUOTENAME(t.name) +
                N' WHERE IdLote = @IdLote' +
                N' AND NULLIF(LTRIM(RTRIM(CAST([Empresa] AS NVARCHAR(200)))), '''') IS NOT NULL' +
                N' AND LTRIM(RTRIM(CAST([Empresa] AS NVARCHAR(200)))) <> LTRIM(RTRIM(@NombreEmpresaLote)) COLLATE DATABASE_DEFAULT'
            FROM sys.tables t
            JOIN sys.schemas s ON s.schema_id = t.schema_id
            WHERE t.name LIKE 'Staging_Ini_%'
              AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = N'Empresa');

            IF @sqlEmp <> N''
            BEGIN
                SET @sqlEmp = N'SELECT @HayEmpresaDistinta = CASE WHEN EXISTS (' + @sqlEmp + N') THEN 1 ELSE 0 END';
                EXEC sp_executesql @sqlEmp,
                     N'@IdLote BIGINT, @NombreEmpresaLote NVARCHAR(200), @HayEmpresaDistinta BIT OUTPUT',
                     @IdLote = @IdLote, @NombreEmpresaLote = @NombreEmpresaLote, @HayEmpresaDistinta = @HayEmpresaDistinta OUTPUT;
            END

            IF @HayEmpresaDistinta = 1
            BEGIN
                INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
                VALUES (@IdLote, NULL, NULL, NULL, N'Empresa', 'Error', 'EMPRESA_DISTINTA',
                        N'Empresa distinta a la del cargue', N'Company different from the one being loaded',
                        N'El archivo contiene información de una empresa distinta a la que está cargando (' + @NombreEmpresaLote + N'). No se permite el cargue. Verifique que el archivo corresponda a la empresa seleccionada.',
                        N'The file contains information from a company different from the one you are loading (' + @NombreEmpresaLote + N'). The load is not allowed. Check that the file belongs to the selected company.');
            END
        END


        ------------------------------------------------
        ---- BLOQUE 14 - CUENTAS_NO_PERMITIDAS_CTE -----
        ------------------------------------------------

        -- En Staging_Ini_CteYnoCte no deben existir ciertas cuentas:
        --   * Cuentas EXACTAMENTE iguales a 11, 14, 16, 17.
        --   * Todas las cuentas que empiezan por 3.
        --   * La cuenta 15 es error sólo si AcPa contiene 'NO CORRIENTE' (LIKE '%NO CORRIENTE%').
        -- Se cuentan cuántas filas incumplen y se reporta un único hallazgo con el total.
        DECLARE @CuentasNoPermitidasCte INT = (
            SELECT COUNT(*)
            FROM dbo.Staging_Ini_CteYnoCte s
            WHERE s.IdLote = @IdLote
              AND (
                    LTRIM(RTRIM(s.Cuenta)) IN ('11','14','16','17')
                 OR LEFT(LTRIM(s.Cuenta), 1) = '3'
                 OR (LTRIM(RTRIM(s.Cuenta)) = '15'
                     AND LTRIM(RTRIM(CAST(s.AcPa AS NVARCHAR(100)))) LIKE N'%NO CORRIENTE%' COLLATE DATABASE_DEFAULT)
                  )
        );

        IF @CuentasNoPermitidasCte > 0
        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, N'Z_CteYnoCte', N'Ini_CteYnoCte', NULL, N'Cuenta', 'Error', 'CUENTAS_NO_PERMITIDAS_CTE',
                    N'Cuentas no permitidas en Corrientes y No Corrientes', N'Not allowed accounts in Current and Non-Current',
                    N'Se encontraron ' + CAST(@CuentasNoPermitidasCte AS NVARCHAR(10)) +
                    N' fila(s) con cuentas que no deben existir en la hoja de Corrientes y No Corrientes: las cuentas 11, 14, 16, 17 y todas las que empiezan por 3 no están permitidas; la cuenta 15 no se permite cuando AcPa contiene ''No Corriente''. Revise y elimine o corrija esas cuentas.',
                    N'Found ' + CAST(@CuentasNoPermitidasCte AS NVARCHAR(10)) +
                    N' row(s) with accounts that must not exist in the Current and Non-Current sheet: accounts 11, 14, 16, 17 and any account starting with 3 are not allowed; account 15 is not allowed when AcPa contains ''Non-Current''. Review and remove or fix those accounts.');
        END


        ------------------------------------------------
        --- BLOQUE 15 - CTE_VS_BALANCE_POR_GRUPO -------
        ------------------------------------------------

        -- Por cada combinación Año-Mes se agrupan las cuentas de Staging_Ini_CteYnoCte por
        -- sus dos primeros dígitos y se suma NuevoSaldo. Ese total debe coincidir con el
        -- NuevoSaldo de la cuenta EXACTA (esos dos dígitos) en Staging_Ini_BalancePrueba
        -- para el mismo Año-Mes. Si difiere, se cuenta como error y se listan los grupos.
        DECLARE @GruposDescuadrados INT = 0;
        DECLARE @GruposLista NVARCHAR(MAX) = NULL;

        ;WITH CteAgrupado AS (
            SELECT s.[Año], s.[Mes], LEFT(LTRIM(s.Cuenta), 2) AS Grupo,
                   SUM(ISNULL(s.NuevoSaldo, 0)) AS TotalCte
            FROM dbo.Staging_Ini_CteYnoCte s
            WHERE s.IdLote = @IdLote
              AND LEN(LTRIM(RTRIM(s.Cuenta))) >= 2
            GROUP BY s.[Año], s.[Mes], LEFT(LTRIM(s.Cuenta), 2)
        ),
        BalanceGrupo AS (
            SELECT b.[Año], b.[Mes], LTRIM(RTRIM(b.Cuenta)) AS Grupo,
                   SUM(ISNULL(b.NuevoSaldo, 0)) AS TotalBalance
            FROM dbo.Staging_Ini_BalancePrueba b
            WHERE b.IdLote = @IdLote
              AND LEN(LTRIM(RTRIM(b.Cuenta))) = 2
            GROUP BY b.[Año], b.[Mes], LTRIM(RTRIM(b.Cuenta))
        ),
        Descuadres AS (
            SELECT c.[Año], c.[Mes], c.Grupo
            FROM CteAgrupado c
            LEFT JOIN BalanceGrupo b
                   ON b.[Año] = c.[Año] AND b.[Mes] = c.[Mes]
                  AND b.Grupo = c.Grupo COLLATE DATABASE_DEFAULT
            WHERE ROUND(c.TotalCte - ISNULL(b.TotalBalance, 0), 2) <> 0
        )
        SELECT @GruposDescuadrados = COUNT(*),
               @GruposLista = STUFF((
                    SELECT TOP (6) NCHAR(10) + N'  • Año ' + LTRIM(RTRIM(CAST(d2.[Año] AS NVARCHAR(20)))) +
                           N' | Mes ' + LTRIM(RTRIM(CAST(d2.[Mes] AS NVARCHAR(20)))) +
                           N' | Cuenta ' + d2.Grupo
                    FROM Descuadres d2
                    ORDER BY LTRIM(RTRIM(CAST(d2.[Año] AS NVARCHAR(20)))),
                             LTRIM(RTRIM(CAST(d2.[Mes] AS NVARCHAR(20)))),
                             d2.Grupo
                    FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 1, N'')
        FROM Descuadres;

        IF @GruposDescuadrados > 0
        BEGIN
            INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
            VALUES (@IdLote, N'Z_CteYnoCte', N'Ini_CteYnoCte', NULL, N'NuevoSaldo', 'Error', 'CTE_VS_BALANCE_POR_GRUPO',
                    N'Descuadre entre Corrientes/No Corrientes y Balance', N'Mismatch between Current/Non-Current and Balance',
                    N'Se encontraron ' + CAST(@GruposDescuadrados AS NVARCHAR(10)) +
                    N' combinación(es) Año-Mes-grupo donde la suma de Corrientes y No Corrientes no coincide con el Balance de Prueba. Combinaciones a revisar:' + ISNULL(@GruposLista, N'') + CASE WHEN @GruposDescuadrados > 6 THEN NCHAR(10) + N'  … y ' + CAST(@GruposDescuadrados - 6 AS NVARCHAR(10)) + N' más' ELSE N'' END,
                    N'Found ' + CAST(@GruposDescuadrados AS NVARCHAR(10)) +
                    N' Year-Month-group combination(s) where the sum of Current/Non-Current does not match the Trial Balance. Combinations to review:' + ISNULL(@GruposLista, N'') + CASE WHEN @GruposDescuadrados > 6 THEN NCHAR(10) + N'  … and ' + CAST(@GruposDescuadrados - 6 AS NVARCHAR(10)) + N' more' ELSE N'' END);
        END

        ------------------------------------------------
        ---- BLOQUE 16 - SEMESTRE_INVALIDO (HistPrecios) ----
        ------------------------------------------------

        -- Hoja personalizada Z_HistPrecios_Churido (Informe histórico de precios de Churido y Ucrania).
        -- La columna Semestre solo puede ser 1 (enero-junio) o 2 (julio-diciembre). Aplica ÚNICAMENTE a las
        -- empresas asignadas a esa hoja en el catálogo (CargueHojasEmpresas, hoy Churido y Ucrania): no hay ids
        -- fijos aquí, así que si se asigna la hoja a otra empresa la regla la cubre sola.
        -- Un hallazgo (Error) por fila inválida, con su número de fila de Excel (máx. 200; si hay más, un resumen).

        IF OBJECT_ID(N'dbo.Staging_Ini_HistPrecios_Churido', N'U') IS NOT NULL
           AND COL_LENGTH(N'dbo.Staging_Ini_HistPrecios_Churido', N'Semestre') IS NOT NULL
           AND EXISTS (SELECT 1
                       FROM dbo.CargueHojas h
                       INNER JOIN dbo.CargueHojasEmpresas he ON he.IdHoja = h.IdHoja
                       WHERE h.TablaIni = N'Ini_HistPrecios_Churido' AND h.Activo = 1
                         AND he.Activo = 1 AND he.IdEmpresa = @IdEmpresa)
        BEGIN
            DECLARE @SemestresInvalidos INT = (
                SELECT COUNT(*)
                FROM dbo.Staging_Ini_HistPrecios_Churido s
                WHERE s.IdLote = @IdLote
                  AND ISNULL(TRY_CONVERT(DECIMAL(10, 2), NULLIF(LTRIM(RTRIM(s.Semestre)), '')), 0) NOT IN (1, 2));

            IF @SemestresInvalidos > 0
            BEGIN
                INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
                SELECT TOP (200) @IdLote, N'Z_HistPrecios_Churido', N'Ini_HistPrecios_Churido', s.NumeroFilaExcel, N'Semestre', 'Error', 'SEMESTRE_INVALIDO',
                       N'Semestre inválido', N'Invalid semester',
                       N'El semestre de esta fila es ' + ISNULL(N'«' + LEFT(NULLIF(LTRIM(RTRIM(s.Semestre)), ''), 30) + N'»', N'vacío') +
                       N'. Solo se permite 1 (enero-junio) o 2 (julio-diciembre).',
                       N'The semester in this row is ' + ISNULL(N'«' + LEFT(NULLIF(LTRIM(RTRIM(s.Semestre)), ''), 30) + N'»', N'empty') +
                       N'. Only 1 (January-June) or 2 (July-December) is allowed.'
                FROM dbo.Staging_Ini_HistPrecios_Churido s
                WHERE s.IdLote = @IdLote
                  AND ISNULL(TRY_CONVERT(DECIMAL(10, 2), NULLIF(LTRIM(RTRIM(s.Semestre)), '')), 0) NOT IN (1, 2)
                ORDER BY s.NumeroFilaExcel;

                IF @SemestresInvalidos > 200
                BEGIN
                    INSERT INTO dbo.CarguesLotesErrores (IdLote, NombreHoja, NombreTabla, NumeroFilaExcel, Columna, Severidad, CodigoRegla, Titulo, TituloEn, Mensaje, MensajeEn)
                    VALUES (@IdLote, N'Z_HistPrecios_Churido', N'Ini_HistPrecios_Churido', NULL, N'Semestre', 'Error', 'SEMESTRE_INVALIDO',
                            N'Semestre inválido', N'Invalid semester',
                            N'Hay ' + CAST(@SemestresInvalidos - 200 AS NVARCHAR(10)) + N' fila(s) más con un semestre distinto de 1 o 2 (arriba se listan las primeras 200).',
                            N'There are ' + CAST(@SemestresInvalidos - 200 AS NVARCHAR(10)) + N' more row(s) with a semester other than 1 or 2 (the first 200 are listed above).');
                END
            END
        END


        -- Cierre: totales y estado del lote.
        DECLARE @TotalErrores INT, @TotalAdvertencias INT;
        SELECT @TotalErrores      = ISNULL(SUM(CASE WHEN Severidad = 'Error'       THEN 1 ELSE 0 END), 0),
               @TotalAdvertencias = ISNULL(SUM(CASE WHEN Severidad = 'Advertencia' THEN 1 ELSE 0 END), 0)
        FROM dbo.CarguesLotesErrores WHERE IdLote = @IdLote;

        UPDATE dbo.CarguesLotes
        SET TotalErrores = @TotalErrores, TotalAdvertencias = @TotalAdvertencias, FechaValidacion = GETDATE(),
            Estado = CASE WHEN @TotalErrores > 0 THEN 'ConErrores'
                          WHEN @TotalAdvertencias > 0 THEN 'ConAdvertencias'
                          ELSE 'ValidadoOk' END
        WHERE IdLote = @IdLote;

        COMMIT TRANSACTION;

        SELECT 1 AS CodMessage, NULL AS ErrorMessage, @TotalErrores AS TotalErrores, @TotalAdvertencias AS TotalAdvertencias;

        --EXEC dbo.sp_ValidarCargueStaging @IdLote = 24;

    END TRY
    BEGIN CATCH
        -- Sin rollback quedaría el DELETE aplicado y el lote sin validar.
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
END
GO
