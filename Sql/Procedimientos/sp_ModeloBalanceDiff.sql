-- Created by GitHub Copilot in SSMS - review carefully before executing
CREATE PROCEDURE [dbo].[sp_ModeloBalanceDiff]
    @IdEmpresa INT, @IdUsuario INT,
    @Masivo TINYINT = 0, @Externo TINYINT = 0,
    @IncluirTesoreria TINYINT = 1, @IdEscenario TINYINT = 1
AS
BEGIN
    SET NOCOUNT ON;
        -- Solo la ejecución raíz crea las tablas # de la ejecucion; las llamadas anidadas las reutilizan dentro de la misma ejecución
    DECLARE @Raiz BIT = CASE WHEN OBJECT_ID('tempdb..#CtxModelo') IS NULL THEN 1 ELSE 0 END, @rc INT, @Persist BIT = 0, @LockPersist NVARCHAR(255) = OBJECT_NAME(@@PROCID) + N'|' + CAST(@IdEmpresa AS NVARCHAR(10)) + N'|' + CAST(@IdEscenario AS NVARCHAR(10));
    IF OBJECT_ID('tempdb..#OutBalanceDiff') IS NOT NULL DELETE FROM #OutBalanceDiff;
    IF @Raiz = 1
    BEGIN
        -- Tablas locales de la ejecucion: aisladas por sesion y visibles en las llamadas anidadas
		CREATE TABLE #CtxModelo (x BIT);
		CREATE TABLE #OutPYG (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorAcumulado MONEY, ValorForecast MONEY, ValorFuturo MONEY, ValorFuturoAcumulado MONEY, ValorPresupuesto MONEY, ValorPresupuestoAcumulado MONEY, ValorPresupuestoConAjuste MONEY);
		CREATE TABLE #OutBalance (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY);
		CREATE TABLE #OutBalanceDiff (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorPresupuesto MONEY, ValorFuturo MONEY, ValorFuturoAcumulado MONEY);
		CREATE TABLE #OutBalancePpto (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorFuturo MONEY, Tabla VARCHAR(500));
		CREATE TABLE #OutTesoreriaPpto (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(100), Descripcion VARCHAR(200), Valor MONEY, ValorAcumulado MONEY, ValorFuturo MONEY, ValorFuturoAcumulado MONEY, ValorForecast MONEY, Tabla VARCHAR(200));
		-- Reuso solo dentro de esta ejecucion: se eliminan solas al terminar el SP raiz
		CREATE TABLE #CachePYG (IdEmpresa INT, VersionCache INT, FechaCache DATETIME2, IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorAcumulado MONEY, ValorForecast MONEY, ValorFuturo MONEY, ValorFuturoAcumulado MONEY, ValorPresupuesto MONEY, ValorPresupuestoAcumulado MONEY, ValorPresupuestoConAjuste MONEY);
		CREATE TABLE #CacheBalance (IdEmpresa INT, VersionCache INT, FechaCache DATETIME2, IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY);
		CREATE TABLE #CacheBalanceDiff (IdEmpresa INT, IncluirTesoreria TINYINT, VersionCache INT, FechaCache DATETIME2, IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorPresupuesto MONEY, ValorFuturo MONEY, ValorFuturoAcumulado MONEY);
		CREATE TABLE #CacheBalancePpto (IdEmpresa INT, IncluirTesoreriaCache TINYINT, VersionCache INT, FechaCache DATETIME2, IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorFuturo MONEY, Tabla VARCHAR(500));


    END
    BEGIN TRY

        DECLARE @NombreEmpresa VARCHAR(300) = (SELECT TOP 1 EmpNombre FROM dbo.Empresas WHERE EmpId = @IdEmpresa);
        DECLARE @Año           INT          = (SELECT TOP 1 AnioEjecucion FROM dbo.ConfiguracionesEmpresas WHERE IdEmpresa = @IdEmpresa);

        -- CACHE POR SESIÓN: la tabla lleva @@SPID en el nombre -> exclusiva de esta conexión.
        -- HIT solo si coincide VersionCache y FechaCache está dentro de la ventana.
        DECLARE @VersionCache    INT = 3;       -- ↑ INCREMENTAR al cambiar la lógica de cálculo
        DECLARE @VentanaCacheSeg INT = 86400;     -- vida útil del caché (segundos)
        DECLARE @TablaCache SYSNAME = N'#CacheBalanceDiff';
        DECLARE @TC   NVARCHAR(300) = QUOTENAME(@TablaCache);
        DECLARE @Cols NVARCHAR(300) = N'IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor, ValorPresupuesto, ValorFuturo, ValorFuturoAcumulado';
        DECLARE @FiltroCache NVARCHAR(500) = N' WHERE IdEmpresa = @pIdEmpresa AND IdEscenario = @pIdEscenario
                 AND IncluirTesoreria = @pIncTes AND VersionCache = @pVer
                 AND FechaCache >= DATEADD(SECOND, -@pVent, SYSDATETIME())';
        DECLARE @ParmsCache NVARCHAR(250) = N'@pIdEmpresa INT, @pIdEscenario TINYINT, @pIncTes TINYINT, @pVer INT, @pVent INT';
        DECLARE @SqlCache NVARCHAR(MAX), @CacheHit BIT = 0;

        -- Descarta caché de esta sesión con esquema antiguo
        IF OBJECT_ID(N'tempdb..' + @TablaCache) IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM tempdb.sys.columns
                           WHERE object_id = OBJECT_ID(N'tempdb..' + @TablaCache) AND name = 'VersionCache')
        BEGIN
            SET @SqlCache = N'DROP TABLE ' + @TC + N';';
            EXEC sp_executesql @SqlCache;
        END

        IF OBJECT_ID(N'tempdb..' + @TablaCache) IS NOT NULL
        BEGIN
            SET @SqlCache = N'IF EXISTS (SELECT 1 FROM ' + @TC + @FiltroCache + N') SET @pHit = 1;';
            DECLARE @ParmsHit NVARCHAR(300) = @ParmsCache + N', @pHit BIT OUTPUT';
            EXEC sp_executesql @SqlCache, @ParmsHit,
                @IdEmpresa, @IdEscenario, @IncluirTesoreria, @VersionCache, @VentanaCacheSeg, @CacheHit OUTPUT;
        END

        IF @CacheHit = 1
        BEGIN
            IF @Externo = 0
            BEGIN
                SET @SqlCache = N'SELECT ' + @Cols + N' FROM ' + @TC + @FiltroCache + N'
                                  ORDER BY Año, Mes, Ord, CASE WHEN Descripcion = ''Deuda actual'' THEN 1 ELSE 0 END;';
                EXEC sp_executesql @SqlCache, @ParmsCache,
                    @IdEmpresa, @IdEscenario, @IncluirTesoreria, @VersionCache, @VentanaCacheSeg;

                IF @Masivo = 0
                    SELECT 1 AS CodMessage, 'Modelo diferencia balance de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;
            END
            ELSE
            BEGIN
                DELETE FROM #OutBalanceDiff;
                SET @SqlCache = N'DELETE FROM #OutBalanceDiff; INSERT INTO #OutBalanceDiff SELECT ' + @Cols + N' FROM ' + @TC + @FiltroCache + N';';
                EXEC sp_executesql @SqlCache, @ParmsCache,
                    @IdEmpresa, @IdEscenario, @IncluirTesoreria, @VersionCache, @VentanaCacheSeg;
            END
            GOTO Fin;
        END

        -- Balance real
        EXEC dbo.sp_ModeloBalance @IdEmpresa, @IdUsuario, 0, 1, @IdEscenario;
        SELECT Año, Mes, Ord, CuentaPUC, Descripcion, Valor INTO #FinalBalance FROM #OutBalance;
        DELETE FROM #OutBalance;

        -- Soporta el JOIN con REL_BalanceDiff y el LAG por Descripcion/CuentaPUC
        CREATE NONCLUSTERED INDEX IX_FinalBalance ON #FinalBalance (Descripcion, CuentaPUC, Año, Mes);

        -- Ingresos PYG
        EXEC dbo.sp_ModeloPYG @IdEmpresa, @IdUsuario, 0, 1, @IdEscenario;
        SELECT Año, Mes, SUM(ISNULL(Valor, 0)) AS ValorIngresos
        INTO #Ingresos
        FROM #OutPYG
        WHERE Descripcion = 'Ingresos'
        GROUP BY Año, Mes;

        DELETE FROM #OutPYG;

        -- Diferencia real mensual
        SELECT B.Año, B.Mes, B.Ord, B.CuentaPUC, LTRIM(RTRIM(B.Descripcion)) AS Descripcion,
               CASE WHEN ISNULL(ING.ValorIngresos, 0) = 0 THEN 0
                    WHEN R.Signo = 'Cambiar signo'
                    THEN (B.Valor - ISNULL(LAG(B.Valor) OVER (PARTITION BY B.Descripcion, B.CuentaPUC ORDER BY B.Año, B.Mes), 0)) * -1
                    ELSE (B.Valor - ISNULL(LAG(B.Valor) OVER (PARTITION BY B.Descripcion, B.CuentaPUC ORDER BY B.Año, B.Mes), 0))
               END AS Valor
        INTO #FinalBalanceDiff
        FROM #FinalBalance B
            INNER JOIN dbo.REL_BalanceDiff R ON R.CuentaPUC = B.CuentaPUC AND R.Descripcion = B.Descripcion
            LEFT  JOIN #Ingresos ING          ON ING.Año = B.Año AND ING.Mes = B.Mes;

        INSERT INTO #FinalBalanceDiff (Año, Mes, Ord, CuentaPUC, Descripcion, Valor)
        SELECT Año, Mes, MIN(Ord), MIN(CuentaPUC), 'Deuda actual', SUM(Valor)
        FROM #FinalBalanceDiff
        WHERE Descripcion IN ('Total obligaciones financieras corrientes', 'Obligaciones financieras no corrientes')
        GROUP BY Año, Mes;

        -- Saldos REALES Dic año-1 (anchor Mes=1)
        SELECT LTRIM(RTRIM(Descripcion)) AS Descripcion, Año, SUM(ISNULL(Valor, 0)) AS Valor
        INTO #BalanceMes12Ant
        FROM #FinalBalance
        WHERE Mes = 12
        GROUP BY LTRIM(RTRIM(Descripcion)), Año;

        INSERT INTO #BalanceMes12Ant (Descripcion, Año, Valor)
        SELECT 'Deuda actual', Año, SUM(Valor)
        FROM #BalanceMes12Ant
        WHERE Descripcion IN ('Total obligaciones financieras corrientes', 'Obligaciones financieras no corrientes')
        GROUP BY Año;

        -- Balance ppto (saldos futuros)
        EXEC dbo.sp_ModeloBalancePpto @IdEmpresa, @IdUsuario, 0, 1, @IncluirTesoreria, @IdEscenario;
        SELECT Año, Mes, Ord, CuentaPUC, LTRIM(RTRIM(Descripcion)) AS Descripcion, Valor, ValorFuturo
        INTO #FinalBalancePpto
        FROM #OutBalancePpto;
        DELETE FROM #OutBalancePpto;

        -- Soporta el LAG y los GROUP BY posteriores
        CREATE NONCLUSTERED INDEX IX_FinalBalancePpto ON #FinalBalancePpto (Descripcion, CuentaPUC, Año, Mes);

        -- Diferencia ppto mensual
        ;WITH BaseConMesAnterior AS (
            SELECT B.Año, B.Mes, B.Ord, B.CuentaPUC, B.Descripcion, B.Valor, R.Signo,
                   ISNULL(LAG(B.Valor) OVER (PARTITION BY B.Descripcion, B.CuentaPUC ORDER BY B.Año, B.Mes), 0) AS ValorMesAnteriorPpto
            FROM #FinalBalancePpto B
                INNER JOIN dbo.REL_BalanceDiff R ON R.Descripcion = B.Descripcion
            WHERE B.Descripcion <> 'Deuda actual'
        )
        SELECT B.Año, B.Mes, B.Ord, B.CuentaPUC, B.Descripcion,
               CASE WHEN B.Signo = 'Cambiar signo'
                    THEN (B.Valor - CASE WHEN B.Mes = 1 THEN ISNULL(BAL12.Valor, 0) ELSE B.ValorMesAnteriorPpto END) * -1
                    ELSE (B.Valor - CASE WHEN B.Mes = 1 THEN ISNULL(BAL12.Valor, 0) ELSE B.ValorMesAnteriorPpto END)
               END AS ValorPresupuesto
        INTO #FinalBalanceDiffPpto
        FROM BaseConMesAnterior B
            LEFT JOIN #BalanceMes12Ant BAL12
                ON BAL12.Descripcion = B.Descripcion AND BAL12.Año = B.Año - 1;

        INSERT INTO #FinalBalanceDiffPpto (Año, Mes, Ord, CuentaPUC, Descripcion, ValorPresupuesto)
        SELECT Año, Mes, MIN(Ord), MIN(CuentaPUC), 'Deuda actual', SUM(ValorPresupuesto)
        FROM #FinalBalanceDiffPpto
        WHERE Descripcion IN ('Total obligaciones financieras corrientes', 'Obligaciones financieras no corrientes')
        GROUP BY Año, Mes;

        -- =========================================================================================
        -- ValorFuturo se calcula PRIMERO sobre el saldo ppto (garantiza 12 meses)
        -- =========================================================================================

        -- Variación futura por Descripcion (columna ValorFuturo del BalancePpto, ya calculada allá)
        SELECT Descripcion, Año, Mes,
               SUM(ISNULL(ValorFuturo, 0)) AS SaldoFuturo,
               MIN(Ord) AS Ord, MIN(CuentaPUC) AS CuentaPUC
        INTO #SaldoFut
        FROM #FinalBalancePpto
        WHERE Descripcion <> 'Deuda actual'
        GROUP BY Descripcion, Año, Mes;

        -- 'Deuda actual' = obligaciones corrientes + no corrientes SIN la 'Deuda nueva (Déficit de tesorería)'.
        -- El total corriente del BalancePpto ya incluye la deuda nueva que viene de Tesorería;
        -- si no se resta, Deuda actual queda mezclada con el déficit (ciclo Tesorería -> Balance).
        INSERT INTO #SaldoFut (Descripcion, Año, Mes, SaldoFuturo, Ord, CuentaPUC)
        SELECT 'Deuda actual', Año, Mes,
               SUM(CASE WHEN Descripcion = 'Deuda nueva (Déficit de tesorería)' THEN -SaldoFuturo ELSE SaldoFuturo END),
               MIN(CASE WHEN Descripcion <> 'Deuda nueva (Déficit de tesorería)' THEN Ord END),
               MIN(CASE WHEN Descripcion <> 'Deuda nueva (Déficit de tesorería)' THEN CuentaPUC END)
        FROM #SaldoFut
        WHERE Descripcion IN ('Total obligaciones financieras corrientes',
                              'Obligaciones financieras no corrientes',
                              'Deuda nueva (Déficit de tesorería)')
        GROUP BY Año, Mes;

        CREATE NONCLUSTERED INDEX IX_SaldoFut ON #SaldoFut (Descripcion, Año, Mes);

        -- ValorFuturo: la columna ValorFuturo de sp_ModeloBalancePpto YA viene como la variación
        -- mensual (ValorFuturo del mes - ValorFuturo del mes inmediatamente anterior; en enero
        -- contra el real de diciembre del año anterior). Por lo tanto NO se vuelve a restar aquí;
        -- sólo se aplica la convención de signo de REL_BalanceDiff, igual que Valor y ValorPresupuesto.
        SELECT S.Descripcion, S.Año, S.Mes, S.Ord, S.CuentaPUC, S.SaldoFuturo,
               CASE WHEN S.Año = @Año
                    THEN S.SaldoFuturo * CASE WHEN R.Signo = 'Cambiar signo' THEN -1 ELSE 1 END
                    ELSE 0
               END AS ValorFuturo
        INTO #ValorFuturoCalc
        FROM #SaldoFut S
            OUTER APPLY (SELECT TOP 1 Signo FROM dbo.REL_BalanceDiff
                         WHERE Descripcion = S.Descripcion) R;

        -- Unifica real + ppto + futuro (FULL OUTER para no perder filas del ppto sin real)
        -- y calcula el acumulado en el mismo paso. IdEscenario va primero porque
        -- #OutBalanceDiff se lee con SELECT * en varios SP.
        ;WITH Base AS (
            SELECT ISNULL(F.Año, VF.Año) AS Año,
                   ISNULL(F.Mes, VF.Mes) AS Mes,
                   ISNULL(F.Ord, VF.Ord) AS Ord,
                   ISNULL(F.CuentaPUC, VF.CuentaPUC) AS CuentaPUC,
                   ISNULL(F.Descripcion, VF.Descripcion) AS Descripcion,
                   ISNULL(F.Valor, 0) AS Valor,
                   ISNULL(PP.ValorPresupuesto, 0) AS ValorPresupuesto,
                   ISNULL(VF.ValorFuturo, 0) AS ValorFuturo
            FROM #FinalBalanceDiff F
                FULL OUTER JOIN #ValorFuturoCalc VF
                    ON VF.Año = F.Año AND VF.Mes = F.Mes AND VF.Descripcion = F.Descripcion
                LEFT JOIN #FinalBalanceDiffPpto PP
                    ON PP.Año = ISNULL(F.Año, VF.Año)
                   AND PP.Mes = ISNULL(F.Mes, VF.Mes)
                   AND PP.Descripcion = ISNULL(F.Descripcion, VF.Descripcion)
        )
        SELECT @IdEscenario AS IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor, ValorPresupuesto, ValorFuturo,
               SUM(ValorFuturo) OVER (PARTITION BY Año, Descripcion ORDER BY Mes ROWS UNBOUNDED PRECEDING) AS ValorFuturoAcumulado
        INTO #FinalBalanceDiffUni
        FROM Base;

        -- Guarda el caché de esta sesión (crea o refresca purgando lo obsoleto)
        IF OBJECT_ID(N'tempdb..' + @TablaCache) IS NULL
            SET @SqlCache = N'SELECT @pIdEmpresa AS IdEmpresa, @pIncTes AS IncluirTesoreria, @pVer AS VersionCache,
                                     SYSDATETIME() AS FechaCache, * INTO ' + @TC + N' FROM #FinalBalanceDiffUni;';
        ELSE
            SET @SqlCache = N'DELETE FROM ' + @TC + N'
                              WHERE (IdEmpresa = @pIdEmpresa AND IdEscenario = @pIdEscenario AND IncluirTesoreria = @pIncTes)
                                 OR VersionCache <> @pVer
                                 OR FechaCache < DATEADD(SECOND, -@pVent, SYSDATETIME());
                              INSERT INTO ' + @TC + N'
                              SELECT @pIdEmpresa, @pIncTes, @pVer, SYSDATETIME(), * FROM #FinalBalanceDiffUni;';

        EXEC sp_executesql @SqlCache, @ParmsCache,
            @IdEmpresa, @IdEscenario, @IncluirTesoreria, @VersionCache, @VentanaCacheSeg;

        -- Persistencia + resultado final. Solo cuando NO es llamada anidada (@Externo = 0):
        -- los SP dependientes consumen #OutBalanceDiff y no deben escribir en la tabla física.
        IF @Externo = 0
        BEGIN
            -- Limpia el resultado previo de esta empresa/escenario
            EXEC @rc = sp_getapplock @Resource = @LockPersist, @LockMode = 'Exclusive', @LockOwner = 'Session', @LockTimeout = 600000; IF @rc >= 0 SET @Persist = 1;
            DELETE FROM dbo.ModeloBalanceDiff
            WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario;

            INSERT INTO dbo.ModeloBalanceDiff
                   (IdEmpresa, IdEscenario, IdUsuario, FechaEjecucion, [Año], Mes, Ord, CuentaPUC, Descripcion,
                    Valor, ValorPresupuesto, ValorFuturo, ValorFuturoAcumulado)
            SELECT @IdEmpresa, IdEscenario, @IdUsuario, GETDATE(), [Año], Mes, Ord, CuentaPUC, Descripcion,
                   Valor, ValorPresupuesto, ValorFuturo, ValorFuturoAcumulado
            FROM   #FinalBalanceDiffUni;

            -- Mismo resultado de siempre, leído desde la tabla física
            SELECT IdEscenario, [Año], Mes, Ord, CuentaPUC, Descripcion, Valor, ValorPresupuesto, ValorFuturo, ValorFuturoAcumulado
            FROM   dbo.ModeloBalanceDiff
            WHERE  IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario
            ORDER BY [Año], Mes, Ord, CASE WHEN Descripcion = 'Deuda actual' THEN 1 ELSE 0 END;
        END
        ELSE
        BEGIN
            DELETE FROM #OutBalanceDiff;
            INSERT INTO #OutBalanceDiff SELECT IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor, ValorPresupuesto, ValorFuturo, ValorFuturoAcumulado

            FROM #FinalBalanceDiffUni;
        END

        --IF @Masivo = 0 AND @Externo = 0
        --    SELECT 1 AS CodMessage, 'Modelo diferencia balance de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;

        --EXEC dbo.sp_ModeloBalanceDiff 1, 1, 0, 0, 1, 1
        --EXEC dbo.sp_ModeloBalanceDiff 6, 1

    END TRY
    BEGIN CATCH
        SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
Fin:
    -- Siempre: libera el bloqueo de persistencia de esta ejecución raíz
    IF @Persist = 1 EXEC sp_releaseapplock @Resource = @LockPersist, @LockOwner = 'Session';
END
GO
