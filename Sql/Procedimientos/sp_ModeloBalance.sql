CREATE PROCEDURE [dbo].[sp_ModeloBalance]
    @IdEmpresa INT, @IdUsuario INT, @Masivo TINYINT=0, @Externo TINYINT=0, @IdEscenario TINYINT = 1
AS
BEGIN
    SET NOCOUNT ON;
        -- Solo la ejecución raíz crea las tablas # de la ejecucion; las llamadas anidadas las reutilizan dentro de la misma ejecución
    DECLARE @Raiz BIT = CASE WHEN OBJECT_ID('tempdb..#CtxModelo') IS NULL THEN 1 ELSE 0 END, @rc INT, @Persist BIT = 0, @LockPersist NVARCHAR(255) = OBJECT_NAME(@@PROCID) + N'|' + CAST(@IdEmpresa AS NVARCHAR(10)) + N'|' + CAST(@IdEscenario AS NVARCHAR(10));
    IF OBJECT_ID('tempdb..#OutBalance') IS NOT NULL DELETE FROM #OutBalance;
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

        CREATE TABLE #BalIni (Tabla VARCHAR(200), Cuenta VARCHAR(200), US MONEY, Año INT, Mes INT, Corriente VARCHAR(200));

        DECLARE @NombreEmpresa VARCHAR(300) = (SELECT TOP 1 EmpNombre FROM dbo.Empresas WHERE EmpId = @IdEmpresa);

        IF NOT EXISTS (SELECT 1 FROM dbo.Ini_BalancePrueba WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario,1) = @IdEscenario)
        BEGIN
            SELECT 0 AS CodMessage, 'La empresa "' + ISNULL(@NombreEmpresa, '') + '" no tiene datos de plantilla cargados.' AS ErrorMessage;
            GOTO Fin;
        END

        UPDATE dbo.Ini_BalancePrueba SET IdUsuarioEjecucion_Log = @IdUsuario, FechaEjecucion_Log = GETDATE() WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario,1) = @IdEscenario;
        UPDATE dbo.Ini_CteYnoCte     SET IdUsuarioEjecucion_Log = @IdUsuario, FechaEjecucion_Log = GETDATE() WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario,1) = @IdEscenario;

        -- CACHE POR SESIÓN: la tabla lleva @@SPID en el nombre -> exclusiva de esta conexión.
        -- HIT solo si coincide VersionCache y FechaCache está dentro de la ventana.
        DECLARE @VersionCache    INT = 3;       -- ↑ INCREMENTAR al cambiar la lógica de cálculo
        DECLARE @VentanaCacheSeg INT = 86400;     -- vida útil del caché (segundos)
        DECLARE @TablaCache SYSNAME = N'#CacheBalance';
        DECLARE @TC NVARCHAR(300) = QUOTENAME(@TablaCache);
        DECLARE @FiltroCache NVARCHAR(400) = N' WHERE IdEmpresa = @pIdEmpresa AND IdEscenario = @pIdEscenario
                 AND VersionCache = @pVer AND FechaCache >= DATEADD(SECOND, -@pVent, SYSDATETIME())';
        DECLARE @ParmsCache NVARCHAR(200) = N'@pIdEmpresa INT, @pIdEscenario TINYINT, @pVer INT, @pVent INT';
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
            DECLARE @ParmsHit NVARCHAR(250) = @ParmsCache + N', @pHit BIT OUTPUT';
            EXEC sp_executesql @SqlCache, @ParmsHit,
                @IdEmpresa, @IdEscenario, @VersionCache, @VentanaCacheSeg, @CacheHit OUTPUT;
        END

        IF @CacheHit = 1
        BEGIN
            DELETE FROM #OutBalance;

            -- SQL dinámico: evita un segundo SELECT INTO #OutBalance en el mismo SP (no compila)
            SET @SqlCache = N'INSERT INTO #OutBalance SELECT IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor
                              FROM ' + @TC + @FiltroCache + N';';
            EXEC sp_executesql @SqlCache, @ParmsCache,
                @IdEmpresa, @IdEscenario, @VersionCache, @VentanaCacheSeg;

            IF @Externo = 0
            BEGIN
                SELECT IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor FROM #OutBalance ORDER BY Año, Mes, Ord;
                DELETE FROM #OutBalance;

                IF @Masivo = 0
                    SELECT 1 AS CodMessage, 'Modelo balance de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;
            END
            GOTO Fin;
        END

        -- Carga inicial desde ambas plantillas en un solo paso
        INSERT INTO #BalIni (Tabla, Cuenta, US, Año, Mes, Corriente)
        SELECT 'Z_BalancePrueba', Cuenta, ISNULL(NuevoSaldo, 0), TRY_CAST(Año AS INT), TRY_CAST(Mes AS INT), 'No aplica'
        FROM dbo.Ini_BalancePrueba WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario,1) = @IdEscenario
        UNION ALL
        SELECT 'Z_CteYnoCte', Cuenta, ISNULL(NuevoSaldo, 0), TRY_CAST(Año AS INT), TRY_CAST(Mes AS INT),
               CASE WHEN AcPa LIKE '%NO CORRIENTE%' THEN 'No corriente' WHEN AcPa IS NULL THEN NULL ELSE 'Corriente' END
        FROM dbo.Ini_CteYnoCte WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario,1) = @IdEscenario;

        -- Índice para el JOIN de signo y el de Detalle
        CREATE NONCLUSTERED INDEX IX_BalIni ON #BalIni (Tabla, Cuenta, Corriente);

        -- Aplica cambio de signo según REL_Balance
        UPDATE B SET B.US = CASE WHEN UPPER(R.Signo) = 'CAMBIAR SIGNO' THEN ISNULL(B.US, 0) * -1 ELSE ISNULL(B.US, 0) END
        FROM #BalIni B
            INNER JOIN dbo.REL_Balance R ON R.CuentaPUC_Calc = B.Cuenta AND R.Tabla = B.Tabla AND ISNULL(R.Corriente, '') = ISNULL(B.Corriente, '')
        WHERE R.Tipo IS NULL OR UPPER(R.Tipo) <> 'CALCULO';

        -- Construye grilla completa Año × Mes con saldos reales
        ;WITH
        Meses   AS (SELECT Mes FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) AS M(Mes)),
        Años    AS (SELECT DISTINCT Año FROM #BalIni WHERE Año IS NOT NULL),
        Cuentas AS (
            SELECT Y.Año, MAX(R.Id) AS Ord, R.CuentaPUC, R.Descripcion, R.Tabla, R.Corriente
            FROM dbo.REL_Balance R CROSS JOIN Años Y
            WHERE R.Tipo IS NULL OR UPPER(R.Tipo) <> 'CALCULO'
            GROUP BY Y.Año, R.CuentaPUC, R.Descripcion, R.Tabla, R.Corriente),
        Detalle AS (
            SELECT B.Año, B.Mes, R.CuentaPUC, R.Descripcion, R.Tabla, R.Corriente, SUM(ISNULL(B.US, 0)) AS Valor
            FROM dbo.REL_Balance R
                INNER JOIN #BalIni B ON R.CuentaPUC_Calc = B.Cuenta AND R.Tabla = B.Tabla AND ISNULL(R.Corriente, '') = ISNULL(B.Corriente, '')
            WHERE (R.Tipo IS NULL OR UPPER(R.Tipo) <> 'CALCULO') AND B.Año IS NOT NULL
            GROUP BY B.Año, B.Mes, R.CuentaPUC, R.Descripcion, R.Tabla, R.Corriente)
        SELECT C.Año, M.Mes, C.Ord, C.CuentaPUC, C.Descripcion, ISNULL(D.Valor, 0) AS Valor
        INTO #FinalBalance
        FROM Cuentas C CROSS JOIN Meses M
            LEFT JOIN Detalle D ON C.Año = D.Año AND C.CuentaPUC = D.CuentaPUC AND C.Descripcion = D.Descripcion
                                AND C.Tabla = D.Tabla AND ISNULL(C.Corriente, '') = ISNULL(D.Corriente, '') AND M.Mes = D.Mes;

        -- Staging para subtotales (Tipo = 'CALCULO')
        CREATE TABLE #Valores (Id INT NULL, Descripcion VARCHAR(500) NOT NULL, Año INT NOT NULL, Mes INT NOT NULL, Valor MONEY NOT NULL);

        INSERT INTO #Valores (Descripcion, Año, Mes, Valor)
        SELECT Descripcion, Año, Mes, Valor FROM #FinalBalance;

        CREATE NONCLUSTERED INDEX IX_ValBalance ON #Valores (Descripcion, Año, Mes);

        CREATE TABLE #ParsedTerms (Term VARCHAR(500), Signo INT);
        DECLARE @Id INT, @Descripcion VARCHAR(500), @Formula VARCHAR(2000), @remaining VARCHAR(2000),
                @sign INT, @matchDesc VARCHAR(500), @matchLen INT;

        -- Cursor secuencial: cada subtotal puede referenciar subtotales anteriores
        SELECT DISTINCT Año INTO #YBal FROM #Valores WHERE Año IS NOT NULL;
        SELECT DISTINCT Descripcion INTO #DescBal FROM #Valores;
        DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT Id, Descripcion, Formula FROM dbo.REL_Balance WHERE UPPER(Tipo) = 'CALCULO' ORDER BY Id;

        OPEN cur;
        FETCH NEXT FROM cur INTO @Id, @Descripcion, @Formula;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            DELETE FROM #ParsedTerms;

            SET @remaining = CASE WHEN LEFT(LTRIM(@Formula), 1) IN ('+', '-') THEN LTRIM(@Formula) ELSE '+' + LTRIM(@Formula) END;

            -- Parser greedy: extrae (signo, término más largo) de #Valores
            WHILE LEN(ISNULL(@remaining, '')) > 0
            BEGIN
                SET @sign = CASE LEFT(@remaining, 1) WHEN '-' THEN -1 ELSE 1 END;
                IF LEFT(@remaining, 1) IN ('+', '-') SET @remaining = SUBSTRING(@remaining, 2, LEN(@remaining));
                IF LEN(ISNULL(@remaining, '')) = 0 BREAK;

                SELECT @matchDesc = NULL, @matchLen = 0;
                SELECT TOP 1 @matchDesc = Descripcion, @matchLen = LEN(Descripcion)
                FROM  #DescBal V
                WHERE  LEFT(@remaining, LEN(Descripcion)) = Descripcion
                ORDER BY LEN(Descripcion) DESC;

                IF @matchDesc IS NOT NULL INSERT INTO #ParsedTerms VALUES (@matchDesc, @sign);
                SET @remaining = CASE WHEN @matchDesc IS NOT NULL THEN LTRIM(SUBSTRING(@remaining, @matchLen + 1, LEN(@remaining))) ELSE '' END;
            END

            -- Calcula subtotal para todos los años × 12 meses
            INSERT INTO #Valores (Id, Descripcion, Año, Mes, Valor)
            SELECT @Id, @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(V.Valor, 0) * T.Signo), 0)
            FROM  #YBal Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN #Valores     V ON V.Descripcion = T.Term AND V.Año = Y.Año AND V.Mes = M.Mes
            GROUP BY Y.Año, M.Mes;
            IF @@ROWCOUNT > 0 AND NOT EXISTS (SELECT 1 FROM #DescBal WHERE Descripcion = @Descripcion) INSERT INTO #DescBal VALUES (@Descripcion);

            FETCH NEXT FROM cur INTO @Id, @Descripcion, @Formula;
        END

        CLOSE cur; DEALLOCATE cur;

        -- Agrega subtotales calculados a #FinalBalance
        INSERT INTO #FinalBalance (Año, Mes, Ord, CuentaPUC, Descripcion, Valor)
        SELECT V.Año, V.Mes, R.Id, R.CuentaPUC, V.Descripcion, V.Valor
        FROM   #Valores V INNER JOIN dbo.REL_Balance R ON R.Id = V.Id
        WHERE  V.Id IS NOT NULL;

        DELETE FROM #OutBalance;

        -- Publica el resultado en tabla global para consumo de otros SPs (IdEscenario primero)
        INSERT INTO #OutBalance SELECT @IdEscenario AS IdEscenario, * FROM #FinalBalance;

        -- Guarda el caché de esta sesión (crea o refresca purgando lo obsoleto)
        IF OBJECT_ID(N'tempdb..' + @TablaCache) IS NULL
            SET @SqlCache = N'SELECT @pIdEmpresa AS IdEmpresa, @pVer AS VersionCache,
                                     SYSDATETIME() AS FechaCache, * INTO ' + @TC + N' FROM #OutBalance;';
        ELSE
            SET @SqlCache = N'DELETE FROM ' + @TC + N'
                              WHERE (IdEmpresa = @pIdEmpresa AND IdEscenario = @pIdEscenario)
                                 OR VersionCache <> @pVer
                                 OR FechaCache < DATEADD(SECOND, -@pVent, SYSDATETIME());
                              INSERT INTO ' + @TC + N'
                              SELECT @pIdEmpresa, @pVer, SYSDATETIME(), * FROM #OutBalance;';

        EXEC sp_executesql @SqlCache, @ParmsCache,
            @IdEmpresa, @IdEscenario, @VersionCache, @VentanaCacheSeg;

        -- Persistencia + resultado final. Solo cuando NO es llamada anidada (@Externo = 0):
        -- los SP dependientes consumen #OutBalance y no deben escribir en la tabla física.
        IF @Externo = 0
        BEGIN
            -- Limpia el resultado previo de esta empresa/escenario
            EXEC @rc = sp_getapplock @Resource = @LockPersist, @LockMode = 'Exclusive', @LockOwner = 'Session', @LockTimeout = 600000; IF @rc >= 0 SET @Persist = 1;
            DELETE FROM dbo.ModeloBalance
            WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario;

            INSERT INTO dbo.ModeloBalance (IdEmpresa, IdEscenario, IdUsuario, FechaEjecucion, [Año], Mes, Ord, CuentaPUC, Descripcion, Valor)
            SELECT @IdEmpresa, IdEscenario, @IdUsuario, GETDATE(), [Año], Mes, Ord, CuentaPUC, Descripcion, Valor
            FROM   #OutBalance;

            -- Mismo resultado de siempre, leído desde la tabla física
            SELECT IdEscenario, [Año], Mes, Ord, CuentaPUC, Descripcion, Valor
            FROM   dbo.ModeloBalance
            WHERE  IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario
            ORDER BY [Año], Mes, Ord;

            DELETE FROM #OutBalance;
        END

        --IF @Masivo = 0 AND @Externo = 0
        --    SELECT 1 AS CodMessage, 'Modelo balance de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;

        --EXEC dbo.sp_ModeloBalance 1, 1, 0, 0, 1
        --EXEC dbo.sp_ModeloBalance 7, 1

    END TRY
    BEGIN CATCH
        SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
Fin:
    -- Siempre: libera el bloqueo de persistencia de esta ejecución raíz
    IF @Persist = 1 EXEC sp_releaseapplock @Resource = @LockPersist, @LockOwner = 'Session';
END
GO
