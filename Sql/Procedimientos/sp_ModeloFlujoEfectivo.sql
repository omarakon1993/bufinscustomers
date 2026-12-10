CREATE PROCEDURE [dbo].[sp_ModeloFlujoEfectivo]
    @IdEmpresa INT, @IdUsuario INT, @Masivo TINYINT = 0, @IdEscenario TINYINT = 1 -- 1 = solo datos, 0 = datos + mensaje
AS
BEGIN
        -- Solo la ejecución raíz crea las tablas # de la ejecucion; las llamadas anidadas las reutilizan dentro de la misma ejecución
    DECLARE @Raiz BIT = CASE WHEN OBJECT_ID('tempdb..#CtxModelo') IS NULL THEN 1 ELSE 0 END, @rc INT, @Persist BIT = 0, @LockPersist NVARCHAR(255) = OBJECT_NAME(@@PROCID) + N'|' + CAST(@IdEmpresa AS NVARCHAR(10)) + N'|' + CAST(@IdEscenario AS NVARCHAR(10));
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

        IF NOT EXISTS (SELECT 1 FROM dbo.Rel_FlujoEfectivo)
        BEGIN
            SELECT 0 AS CodMessage, 'No existe configuración en Rel_FlujoEfectivo.' AS ErrorMessage;
            GOTO Fin;
        END

        -- Fuentes: PYG y diferencias de balance.
        -- IdEscenario va primero: sp_ModeloPYG lo devuelve como primera columna (si falta, Msg 213).
        CREATE TABLE #DatosPYG (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(200), Descripcion VARCHAR(200), Valor MONEY,
                                ValorAcumulado MONEY, ValorForecast MONEY,ValorFuturo MONEY,ValorFuturoAcumulado MONEY, ValorPresupuesto MONEY, ValorPresupuestoAcumulado MONEY,
                                ValorPresupuestoConAjuste MONEY);
        BEGIN TRY
            -- @Externo=1: escribe #OutPYG en vez de devolver result set (evita romper INSERT...EXEC).
            EXEC dbo.sp_ModeloPYG @IdEmpresa, @IdUsuario, 1, @Externo = 1, @IdEscenario = @IdEscenario;
            IF OBJECT_ID('tempdb..#OutPYG') IS NOT NULL
            BEGIN
                INSERT INTO #DatosPYG SELECT * FROM #OutPYG;
                DELETE FROM #OutPYG;
            END
        END TRY BEGIN CATCH DELETE FROM #OutPYG; END CATCH

        -- IdEscenario primero, igual que #OutBalanceDiff.
        CREATE TABLE #DatosBalDiff (IdEscenario TINYINT, Año INT, Mes INT, Ord INT, CuentaPUC VARCHAR(500), Descripcion VARCHAR(500), Valor MONEY, ValorPresupuesto MONEY, ValorFuturo MONEY, ValorFuturoAcumulado MONEY);
        BEGIN TRY
            -- @IncluirTesoreria=1: sin esto el ppto de deuda llega sin movimientos de tesorería
            -- y 'Cambio en deuda neta' queda mal. No hay recursión: TesoreriaPpto llama a
            -- BalanceDiff con @IncluirTesoreria=0 fijo, cerrando la cadena.
            EXEC dbo.sp_ModeloBalanceDiff @IdEmpresa, @IdUsuario, 1, 1, @IncluirTesoreria = 1, @IdEscenario = @IdEscenario;
            IF OBJECT_ID('tempdb..#OutBalanceDiff') IS NOT NULL
            BEGIN
                INSERT INTO #DatosBalDiff SELECT * FROM #OutBalanceDiff;
                DELETE FROM #OutBalanceDiff;
            END
        END TRY BEGIN CATCH END CATCH

        -- Saldos REALES de diciembre por año (origen: sp_ModeloBalance, NO BalancePpto).
        -- Son el ancla de enero para las cuentas que llegan como saldo acumulado.
        CREATE TABLE #BalanceDic (Descripcion VARCHAR(500), Año INT, Valor MONEY);
        BEGIN TRY
            EXEC dbo.sp_ModeloBalance @IdEmpresa, @IdUsuario, 0, 1, @IdEscenario = @IdEscenario;
            IF OBJECT_ID('tempdb..#OutBalance') IS NOT NULL
            BEGIN
                INSERT INTO #BalanceDic (Descripcion, Año, Valor)
                SELECT LTRIM(RTRIM(Descripcion)), Año, SUM(ISNULL(Valor, 0))
                FROM   #OutBalance
                WHERE  Mes = 12 AND Descripcion IS NOT NULL
                GROUP BY LTRIM(RTRIM(Descripcion)), Año;
                DELETE FROM #OutBalance;
            END
        END TRY BEGIN CATCH DELETE FROM #OutBalance; END CATCH

        CREATE NONCLUSTERED INDEX IX_BalDic ON #BalanceDic (Descripcion, Año) INCLUDE (Valor);

        -- Staging de real, presupuesto, futuro y futuro acumulado (mismo patrón que FlujoCaja).
        CREATE TABLE #Valores     (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, Valor MONEY, TieneReal BIT NOT NULL DEFAULT 0);
        CREATE TABLE #ValoresPpto (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, Valor MONEY);
        CREATE TABLE #ValoresFuturo     (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, Valor MONEY);
        CREATE TABLE #ValoresFuturoAcum (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, FuturoAcumulado MONEY);

        INSERT INTO #Valores (Descripcion, Año, Mes, Valor, TieneReal)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, Valor, 1 FROM #DatosPYG    WHERE Descripcion IS NOT NULL UNION ALL
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, Valor, 1 FROM #DatosBalDiff WHERE Descripcion IS NOT NULL;

        INSERT INTO #ValoresPpto (Descripcion, Año, Mes, Valor)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ValorPresupuesto FROM #DatosPYG    WHERE Descripcion IS NOT NULL UNION ALL
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ValorPresupuesto FROM #DatosBalDiff WHERE Descripcion IS NOT NULL;

        -- PYG ya entrega ValorFuturo como MOVIMIENTO del mes: se toma tal cual.
        INSERT INTO #ValoresFuturo (Descripcion, Año, Mes, Valor)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ISNULL(ValorFuturo, 0)
        FROM   #DatosPYG WHERE Descripcion IS NOT NULL;

        -- BalanceDiff entrega ValorFuturo como SALDO ACUMULADO -> se convierte a variación del mes.
        -- En ENERO no se resta el LAG sino el saldo REAL de diciembre anterior (#BalanceDic),
        -- ajustado con la convención de signo de REL_BalanceDiff.
        -- Creado por GitHub Copilot en SSMS - revisar antes de ejecutar
        ;WITH SaldoConPrev AS (
            SELECT B.Año, B.Mes, B.Ord, B.CuentaPUC,
                   LTRIM(RTRIM(B.Descripcion)) AS Descripcion,
                   ISNULL(B.ValorFuturo, 0) AS SaldoFuturo,
                   -- Mes sin información: sin saldo futuro, sin real y sin presupuesto
                   CASE WHEN ISNULL(B.ValorFuturo, 0) = 0
                         AND ISNULL(B.Valor, 0) = 0
                         AND ISNULL(B.ValorPresupuesto, 0) = 0
                        THEN 1 ELSE 0 END AS SinDatos,
                   LAG(ISNULL(B.ValorFuturo, 0)) OVER (PARTITION BY B.Descripcion, B.CuentaPUC, B.Ord
                                                       ORDER BY B.Año, B.Mes) AS SaldoMesAnterior
            FROM   #DatosBalDiff B
            WHERE  B.Descripcion IS NOT NULL
        )
        INSERT INTO #ValoresFuturo (Descripcion, Año, Mes, Valor)
        SELECT S.Descripcion, S.Año, S.Mes,
               -- Sin regla SinDatos: si el mes no trae saldo, la variación es 0 - saldo anterior
               -- (ej. Inventarios sep-2026 = 0 - (-2035259.80) = 2035259.80).
               S.SaldoFuturo - CASE WHEN S.Mes = 1
                     THEN ISNULL(DIC.Valor, 0) * CASE WHEN SG.Signo = 'Cambiar signo' THEN -1 ELSE 1 END
                     ELSE ISNULL(S.SaldoMesAnterior, 0)
                END
        FROM   SaldoConPrev S
               OUTER APPLY (SELECT TOP 1 D.Valor FROM #BalanceDic D
                            WHERE D.Descripcion = S.Descripcion AND D.Año = S.Año - 1) DIC
               OUTER APPLY (SELECT TOP 1 R.Signo FROM dbo.REL_BalanceDiff R
                            WHERE R.Descripcion = S.Descripcion) SG;

        INSERT INTO #ValoresFuturoAcum (Descripcion, Año, Mes, FuturoAcumulado)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ISNULL(ValorFuturoAcumulado, 0) FROM #DatosPYG    WHERE Descripcion IS NOT NULL UNION ALL
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ISNULL(ValorFuturoAcumulado, 0) FROM #DatosBalDiff WHERE Descripcion IS NOT NULL;

        DROP TABLE #DatosPYG; DROP TABLE #DatosBalDiff;

        CREATE NONCLUSTERED INDEX IX_Val        ON #Valores           (Descripcion, Año, Mes);
        CREATE NONCLUSTERED INDEX IX_ValPpto    ON #ValoresPpto       (Descripcion, Año, Mes);
        CREATE NONCLUSTERED INDEX IX_ValFuturo  ON #ValoresFuturo     (Descripcion, Año, Mes);
        CREATE NONCLUSTERED INDEX IX_ValFutAcum ON #ValoresFuturoAcum (Descripcion, Año, Mes);

        CREATE TABLE #ParsedTerms (Term VARCHAR(500), Signo INT);
        DECLARE @Id INT, @Descripcion VARCHAR(500), @Formula VARCHAR(2000), @remaining VARCHAR(2000),
                @sign INT, @matchDesc VARCHAR(500), @matchLen INT;

        -- Cursor secuencial: cada fila puede referenciar resultados de filas anteriores
        -- [19] Conjuntos invariantes precalculados una sola vez
		SELECT DISTINCT Año INTO #YVal  FROM #Valores       WHERE Año IS NOT NULL;
		SELECT DISTINCT Año INTO #YPpto FROM #ValoresPpto   WHERE Año IS NOT NULL;
		SELECT DISTINCT Año INTO #YFut  FROM #ValoresFuturo WHERE Año IS NOT NULL;
		SELECT DISTINCT Descripcion INTO #DescVal FROM #Valores;
		DECLARE @DescPrev VARCHAR(500) = NULL, @HayPrev BIT = 0;
		DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT Id, Descripcion, CuentaPUC_Calc FROM dbo.Rel_FlujoEfectivo ORDER BY Id;

        OPEN cur;
        FETCH NEXT FROM cur INTO @Id, @Descripcion, @Formula;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- [19] Agrega la descripción calculada en la vuelta anterior (equivale al SELECT DISTINCT original)
			IF @HayPrev = 1 AND NOT EXISTS (SELECT 1 FROM #DescVal WHERE Descripcion = @DescPrev OR (Descripcion IS NULL AND @DescPrev IS NULL))
			   AND EXISTS (SELECT 1 FROM #Valores WHERE Descripcion = @DescPrev OR (Descripcion IS NULL AND @DescPrev IS NULL))
				INSERT INTO #DescVal (Descripcion) VALUES (@DescPrev);
			SELECT @DescPrev = @Descripcion, @HayPrev = 1;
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
                FROM  #DescVal V
                WHERE  LEFT(@remaining, LEN(Descripcion)) = Descripcion
                ORDER BY LEN(Descripcion) DESC;

                IF @matchDesc IS NOT NULL INSERT INTO #ParsedTerms VALUES (@matchDesc, @sign);
                SET @remaining = CASE WHEN @matchDesc IS NOT NULL THEN LTRIM(SUBSTRING(@remaining, @matchLen + 1, LEN(@remaining))) ELSE '' END;
            END

            -- Calcula real y presupuesto: todos los años × 12 meses
            INSERT INTO #Valores (Id, Descripcion, Año, Mes, Valor, TieneReal)
            SELECT @Id, @Descripcion, Y.Año, M.Mes,
                   ISNULL(SUM(ISNULL(V.Valor, 0) * T.Signo), 0),
                   CAST(MAX(ISNULL(CAST(V.TieneReal AS TINYINT), 0)) AS BIT)
            FROM  #YVal Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN (SELECT Descripcion, Año, Mes, Valor, TieneReal,
                                   ROW_NUMBER() OVER (PARTITION BY Descripcion, Año, Mes ORDER BY Id DESC) AS rn
                            FROM #Valores WHERE Descripcion IN (SELECT Term FROM #ParsedTerms)) V ON V.Descripcion = T.Term AND V.Año = Y.Año AND V.Mes = M.Mes AND V.rn = 1
            GROUP BY Y.Año, M.Mes;

            INSERT INTO #ValoresPpto (Id, Descripcion, Año, Mes, Valor)
            SELECT @Id, @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(V.Valor, 0) * T.Signo), 0)
            FROM  #YPpto Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN (SELECT Descripcion, Año, Mes, Valor,
                                   ROW_NUMBER() OVER (PARTITION BY Descripcion, Año, Mes ORDER BY Id DESC) AS rn
                            FROM #ValoresPpto WHERE Descripcion IN (SELECT Term FROM #ParsedTerms)) V ON V.Descripcion = T.Term AND V.Año = Y.Año AND V.Mes = M.Mes AND V.rn = 1
            GROUP BY Y.Año, M.Mes;

            -- Mismo parseo sobre ValorFuturo y ValorFuturoAcumulado: los subtotales heredan
            -- el futuro de sus términos.
            INSERT INTO #ValoresFuturo (Id, Descripcion, Año, Mes, Valor)
            SELECT @Id, @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(V.Valor, 0) * T.Signo), 0)
            FROM  #YFut Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN (SELECT Descripcion, Año, Mes, Valor,
                                   ROW_NUMBER() OVER (PARTITION BY Descripcion, Año, Mes ORDER BY Id DESC) AS rn
                            FROM #ValoresFuturo WHERE Descripcion IN (SELECT Term FROM #ParsedTerms)) V ON V.Descripcion = T.Term AND V.Año = Y.Año AND V.Mes = M.Mes AND V.rn = 1
            GROUP BY Y.Año, M.Mes;

            INSERT INTO #ValoresFuturoAcum (Id, Descripcion, Año, Mes, FuturoAcumulado)
            SELECT @Id, @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(V.FuturoAcumulado, 0) * T.Signo), 0)
            FROM  (SELECT DISTINCT Año FROM #ValoresFuturoAcum WHERE Año IS NOT NULL) Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN (SELECT Descripcion, Año, Mes, FuturoAcumulado,
                                   ROW_NUMBER() OVER (PARTITION BY Descripcion, Año, Mes ORDER BY Id DESC) AS rn
                            FROM #ValoresFuturoAcum WHERE Descripcion IN (SELECT Term FROM #ParsedTerms)) V ON V.Descripcion = T.Term AND V.Año = Y.Año AND V.Mes = M.Mes AND V.rn = 1
            GROUP BY Y.Año, M.Mes;

            FETCH NEXT FROM cur INTO @Id, @Descripcion, @Formula;
        END

        CLOSE cur; DEALLOCATE cur;

        -- El armado final cruza por Id, no por Descripcion.
        CREATE NONCLUSTERED INDEX IX_ValPpto_Id    ON #ValoresPpto       (Id, Año, Mes) INCLUDE (Valor);
        CREATE NONCLUSTERED INDEX IX_ValFuturo_Id  ON #ValoresFuturo     (Id, Año, Mes) INCLUDE (Valor);
        CREATE NONCLUSTERED INDEX IX_ValFutAcum_Id ON #ValoresFuturoAcum (Id, Año, Mes) INCLUDE (FuturoAcumulado);

        -- Resultado final con acumulados por (Año, Id): se persiste y se devuelve desde la tabla física.
        EXEC @rc = sp_getapplock @Resource = @LockPersist, @LockMode = 'Exclusive', @LockOwner = 'Session', @LockTimeout = 600000; IF @rc >= 0 SET @Persist = 1;
            DELETE FROM dbo.ModeloFlujoEfectivo WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario;

        -- Arma el detalle cruzando por Id. ValorFuturo se expone TAL CUAL viene del origen
        -- (sp_ModeloBalanceDiff / sp_ModeloPYG), igual que en sp_ModeloFlujoCaja.
        ;WITH Base AS (
            SELECT V.Año, V.Mes, V.Id, R.CuentaPUC, V.Descripcion,
                   ISNULL(V.Valor,  0) AS Valor,
                   ISNULL(VP.Valor, 0) AS ValorPresupuesto,
                   ISNULL(VF.Valor, 0) AS ValorFuturo
            FROM   #Valores V
                       INNER JOIN dbo.Rel_FlujoEfectivo R ON R.Id  = V.Id
                       LEFT  JOIN #ValoresPpto VP          ON VP.Id = V.Id AND VP.Año = V.Año AND VP.Mes = V.Mes
                       LEFT  JOIN #ValoresFuturo VF        ON VF.Id = V.Id AND VF.Año = V.Año AND VF.Mes = V.Mes
            WHERE  V.Id IS NOT NULL
        )
        INSERT INTO dbo.ModeloFlujoEfectivo (IdEmpresa, IdEscenario, IdUsuario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor,
                                             ValorAcumulado, ValorFuturo, ValorFuturoAcumulado,
                                             ValorPresupuesto, ValorPresupuestoAcumulado)
        SELECT @IdEmpresa, @IdEscenario, @IdUsuario, Año, Mes, Id AS Ord, CuentaPUC, Descripcion, Valor,
               SUM(Valor)       OVER (PARTITION BY Año, Id ORDER BY Mes ROWS UNBOUNDED PRECEDING) AS ValorAcumulado,
               ValorFuturo,
               SUM(ValorFuturo) OVER (PARTITION BY Año, Id ORDER BY Mes ROWS UNBOUNDED PRECEDING) AS ValorFuturoAcumulado,
               ValorPresupuesto,
               SUM(ValorPresupuesto) OVER (PARTITION BY Año, Id ORDER BY Mes ROWS UNBOUNDED PRECEDING) AS ValorPresupuestoAcumulado
        FROM   Base;

        SELECT IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor,
               ValorAcumulado, ValorFuturo, ValorFuturoAcumulado,
               ValorPresupuesto, ValorPresupuestoAcumulado
        FROM   dbo.ModeloFlujoEfectivo
        WHERE  IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario
        ORDER BY Año, Mes, Ord;

        --IF @Masivo = 0
        --    SELECT 1 AS CodMessage, 'Modelo Flujo de Efectivo de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;

        --EXEC dbo.sp_ModeloFlujoEfectivo 1, 1, 0, 1
        --EXEC dbo.sp_ModeloFlujoEfectivo 7,1
        --EXEC dbo.sp_ModeloFlujoEfectivo 6,1

    END TRY
    BEGIN CATCH
        SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
Fin:
    -- Siempre: libera el bloqueo de persistencia de esta ejecución raíz
    IF @Persist = 1 EXEC sp_releaseapplock @Resource = @LockPersist, @LockOwner = 'Session';
END
GO
