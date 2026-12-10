CREATE PROCEDURE [dbo].[sp_ModeloFlujoCaja]
    @IdEmpresa INT, @IdUsuario INT, @Masivo TINYINT = 0, @IdEscenario TINYINT = 1 -- 1 = solo datos, 0 = datos + mensaje
AS
BEGIN

    SET NOCOUNT ON;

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

        IF NOT EXISTS (SELECT 1 FROM dbo.Rel_FlujoCaja)
        BEGIN
            SELECT 0 AS CodMessage, 'No existe configuración en Rel_FlujoCaja.' AS ErrorMessage;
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

        -- Saldos REALES de diciembre por año (origen: sp_ModeloBalance, NO sp_ModeloBalancePpto).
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

        -- Staging real, presupuesto, futuro y futuro acumulado
        CREATE TABLE #Valores     (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, Valor MONEY);
        CREATE TABLE #ValoresPpto (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, Valor MONEY);
        CREATE TABLE #ValoresFuturo (Id INT NULL, Descripcion VARCHAR(500), Año INT, Mes INT, Valor MONEY);
        CREATE TABLE #ValoresFuturoAcum (Descripcion VARCHAR(500), Año INT, Mes INT, FuturoAcumulado MONEY);

        INSERT INTO #Valores (Descripcion, Año, Mes, Valor)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, Valor            FROM #DatosPYG    WHERE Descripcion IS NOT NULL UNION ALL
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, Valor            FROM #DatosBalDiff WHERE Descripcion IS NOT NULL;

        INSERT INTO #ValoresPpto (Descripcion, Año, Mes, Valor)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ValorPresupuesto FROM #DatosPYG    WHERE Descripcion IS NOT NULL UNION ALL
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ValorPresupuesto FROM #DatosBalDiff WHERE Descripcion IS NOT NULL;

        -- Capturar ValorFuturoAcumulado según origen definido en Rel_FlujoCaja.Tabla
        INSERT INTO #ValoresFuturoAcum (Descripcion, Año, Mes, FuturoAcumulado)
        -- Del PYG: solo las descripciones que provienen de Z_PYGDetallado
        SELECT LTRIM(RTRIM(P.Descripcion)), P.Año, P.Mes, ISNULL(P.ValorFuturoAcumulado, 0)
        FROM #DatosPYG P
            INNER JOIN dbo.Rel_FlujoCaja R ON R.Descripcion = P.Descripcion
        WHERE P.Descripcion IS NOT NULL
          AND R.Tabla = 'Z_PYGDetallado'
        UNION ALL
        -- Del Balance: filas que se muestran directamente (Tabla = 'Rel_DifBal')
        -- Estas se matchean por CuentaPUC_Calc y usan R.Descripcion como nombre final
        SELECT LTRIM(RTRIM(R.Descripcion)), B.Año, B.Mes, ISNULL(B.ValorFuturoAcumulado, 0)
        FROM #DatosBalDiff B
            INNER JOIN dbo.Rel_FlujoCaja R ON R.CuentaPUC_Calc = B.Descripcion
        WHERE B.Descripcion IS NOT NULL
          AND R.Tabla = 'Rel_DifBal'
        UNION ALL
        -- Del Balance: componentes base que no aparecen directamente en FlujoCaja
        -- (solo se usan como componentes de cálculos posteriores)
        SELECT LTRIM(RTRIM(B.Descripcion)), B.Año, B.Mes, ISNULL(B.ValorFuturoAcumulado, 0)
        FROM #DatosBalDiff B
        WHERE B.Descripcion IS NOT NULL
          AND NOT EXISTS (
              -- Excluye si aparece como Descripcion en Rel_FlujoCaja (ya se procesó arriba o se calculará en cursor)
              SELECT 1 FROM dbo.Rel_FlujoCaja R WHERE R.Descripcion = B.Descripcion
          )
          AND NOT EXISTS (
              -- Excluye si aparece como CuentaPUC_Calc en Rel_DifBal (ya se procesó en el UNION anterior)
              SELECT 1 FROM dbo.Rel_FlujoCaja R WHERE R.CuentaPUC_Calc = B.Descripcion AND R.Tabla = 'Rel_DifBal'
          );
        -- Nota: Las filas con Tabla = 'Rel_FlujoCaja' se calculan SOLO en el cursor

        -- ValorFuturo del PYG: se toma tal cual (ya viene como movimiento del mes).
        INSERT INTO #ValoresFuturo (Descripcion, Año, Mes, Valor)
        SELECT LTRIM(RTRIM(Descripcion)), Año, Mes, ValorFuturo FROM #DatosPYG WHERE Descripcion IS NOT NULL;

        -- ValorFuturo del BalanceDiff llega como SALDO ACUMULADO -> se convierte a VARIACIÓN del mes:
        -- mes - (mes-1); en enero contra el saldo REAL de diciembre anterior (#BalanceDic),
        -- ajustado con la convención de signo de REL_BalanceDiff.
        ;WITH SaldoConPrev AS (
            SELECT B.Año, B.Mes, B.Ord, B.CuentaPUC,
                   LTRIM(RTRIM(B.Descripcion)) AS Descripcion,
                   ISNULL(B.ValorFuturo, 0) AS SaldoFuturo,
                   -- Mes sin información (sin saldo futuro, sin real y sin presupuesto): no genera variación.
                   -- Evita que el saldo del último mes con datos aparezca como movimiento del mes siguiente.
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
               S.SaldoFuturo - CASE WHEN S.Mes = 1
                                    THEN ISNULL(DIC.Valor, 0) * CASE WHEN SG.Signo = 'Cambiar signo' THEN -1 ELSE 1 END
                                    ELSE ISNULL(S.SaldoMesAnterior, 0)
                               END
        FROM   SaldoConPrev S
               OUTER APPLY (SELECT TOP 1 D.Valor FROM #BalanceDic D
                            WHERE D.Descripcion = S.Descripcion AND D.Año = S.Año - 1) DIC
               OUTER APPLY (SELECT TOP 1 R.Signo FROM dbo.REL_BalanceDiff R
                            WHERE R.Descripcion = S.Descripcion) SG;

        -- Meses con ejecución real: mismo criterio que sp_ModeloPYG (fila 'Ingresos' del PYG con valor <> 0).
        -- Se captura ANTES de eliminar #DatosPYG y antes de que el cursor agregue filas calculadas a #Valores.
        CREATE TABLE #MesesConReal (Año INT NOT NULL, Mes INT NOT NULL);

        INSERT INTO #MesesConReal (Año, Mes)
        SELECT DISTINCT Año, Mes
        FROM   #DatosPYG
        WHERE  LTRIM(RTRIM(Descripcion)) = 'Ingresos' AND ISNULL(Valor, 0) <> 0
          AND  Año IS NOT NULL AND Mes IS NOT NULL;

        DROP TABLE #DatosPYG; DROP TABLE #DatosBalDiff;

        CREATE NONCLUSTERED INDEX IX_Val        ON #Valores        (Descripcion, Año, Mes);
        CREATE NONCLUSTERED INDEX IX_ValPpto    ON #ValoresPpto    (Descripcion, Año, Mes);
        CREATE NONCLUSTERED INDEX IX_ValFuturo  ON #ValoresFuturo  (Descripcion, Año, Mes);
        CREATE NONCLUSTERED INDEX IX_ValFutAcum ON #ValoresFuturoAcum (Descripcion, Año, Mes);

        CREATE TABLE #ParsedTerms (Term VARCHAR(500), Signo INT);
        DECLARE @Id INT, @Descripcion VARCHAR(500), @Formula VARCHAR(2000), @Tabla VARCHAR(100), @remaining VARCHAR(2000),
                @sign INT, @matchDesc VARCHAR(500), @matchLen INT;

        -- Cursor secuencial: cada fila puede referenciar resultados de filas anteriores
        -- [19] Conjuntos invariantes precalculados una sola vez
		SELECT DISTINCT Año INTO #YVal  FROM #Valores       WHERE Año IS NOT NULL;
		SELECT DISTINCT Año INTO #YPpto FROM #ValoresPpto   WHERE Año IS NOT NULL;
		SELECT DISTINCT Año INTO #YFut  FROM #ValoresFuturo WHERE Año IS NOT NULL;
		SELECT DISTINCT Descripcion INTO #DescVal FROM #Valores;
		DECLARE @DescPrev VARCHAR(500) = NULL, @HayPrev BIT = 0;
		DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT Id, Descripcion, CuentaPUC_Calc, Tabla FROM dbo.Rel_FlujoCaja ORDER BY Id;

        OPEN cur;
        FETCH NEXT FROM cur INTO @Id, @Descripcion, @Formula, @Tabla;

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
            INSERT INTO #Valores (Id, Descripcion, Año, Mes, Valor)
            SELECT @Id, @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(V.Valor, 0) * T.Signo), 0)
            FROM  #YVal Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN (SELECT Descripcion, Año, Mes, Valor,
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

            INSERT INTO #ValoresFuturo (Id, Descripcion, Año, Mes, Valor)
            SELECT @Id, @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(V.Valor, 0) * T.Signo), 0)
            FROM  #YFut Y
                CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                LEFT  JOIN #ParsedTerms T ON 1 = 1
                LEFT  JOIN (SELECT Descripcion, Año, Mes, Valor,
                                   ROW_NUMBER() OVER (PARTITION BY Descripcion, Año, Mes ORDER BY Id DESC) AS rn
                            FROM #ValoresFuturo WHERE Descripcion IN (SELECT Term FROM #ParsedTerms)) V ON V.Descripcion = T.Term AND V.Año = Y.Año AND V.Mes = M.Mes AND V.rn = 1
            GROUP BY Y.Año, M.Mes;

            -- Recalcula FuturoAcumulado si es subtotal interno, o si la fórmula es compuesta
            -- y distinta de la propia descripción.
            DECLARE @NumComponentes INT = (SELECT COUNT(*) FROM #ParsedTerms);

            IF @Tabla = 'Rel_FlujoCaja' OR (@NumComponentes > 1 AND @Formula <> @Descripcion)
            BEGIN
                DELETE FROM #ValoresFuturoAcum WHERE Descripcion = @Descripcion;

                INSERT INTO #ValoresFuturoAcum (Descripcion, Año, Mes, FuturoAcumulado)
                SELECT @Descripcion, Y.Año, M.Mes, ISNULL(SUM(ISNULL(VFA.FuturoAcumulado, 0) * T.Signo), 0)
                FROM  (SELECT DISTINCT Año FROM #ValoresFuturoAcum WHERE Año IS NOT NULL) Y
                    CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) M(Mes)
                    LEFT  JOIN #ParsedTerms T ON 1 = 1
                    LEFT  JOIN (SELECT Descripcion, Año, Mes, FuturoAcumulado,
                                       ROW_NUMBER() OVER (PARTITION BY Descripcion, Año, Mes ORDER BY Descripcion) AS rn
                                FROM #ValoresFuturoAcum) VFA ON VFA.Descripcion = T.Term AND VFA.Año = Y.Año AND VFA.Mes = M.Mes AND VFA.rn = 1
                GROUP BY Y.Año, M.Mes;
            END

            FETCH NEXT FROM cur INTO @Id, @Descripcion, @Formula, @Tabla;
        END

        CLOSE cur; DEALLOCATE cur;

        -- El armado final cruza por Id; #MesesConReal se cruza por Año+Mes.
        CREATE NONCLUSTERED INDEX IX_ValPpto_Id   ON #ValoresPpto   (Id, Año, Mes) INCLUDE (Valor);
        CREATE NONCLUSTERED INDEX IX_ValFuturo_Id ON #ValoresFuturo (Id, Año, Mes) INCLUDE (Valor);
        CREATE NONCLUSTERED INDEX IX_MesesReal    ON #MesesConReal  (Año, Mes);

        -- Arma el detalle y calcula acumulados por (Año, Id) en un solo paso.
        ;WITH Base AS (
            SELECT V.Año, V.Mes, V.Id, R.CuentaPUC, V.Descripcion,
                   ISNULL(V.Valor,  0) AS Valor,
                   ISNULL(VP.Valor, 0) AS ValorPresupuesto,
                   ISNULL(VFA.FuturoAcumulado, 0) AS FuturoAcumulado,
                   ISNULL(VF.Valor, 0) AS ValorFuturo
            FROM   #Valores V
                       INNER JOIN dbo.Rel_FlujoCaja R ON R.Id  = V.Id
                       LEFT  JOIN #ValoresPpto VP      ON VP.Id = V.Id AND VP.Año = V.Año AND VP.Mes = V.Mes
                       LEFT  JOIN #ValoresFuturoAcum VFA ON VFA.Descripcion = V.Descripcion AND VFA.Año = V.Año AND VFA.Mes = V.Mes
                       LEFT  JOIN #ValoresFuturo VF    ON VF.Id = V.Id AND VF.Año = V.Año AND VF.Mes = V.Mes
            WHERE  V.Id IS NOT NULL
        )
        SELECT Año, Mes, Id, CuentaPUC, Descripcion, Valor, ValorPresupuesto, FuturoAcumulado, ValorFuturo,
               SUM(Valor)            OVER (PARTITION BY Año, Id ORDER BY Mes ROWS UNBOUNDED PRECEDING) AS AcumValor,
               SUM(ValorPresupuesto) OVER (PARTITION BY Año, Id) AS TotalPpto,
               SUM(ValorPresupuesto) OVER (PARTITION BY Año, Id ORDER BY Mes ROWS UNBOUNDED PRECEDING) AS AcumPpto
        INTO #FinalCalc FROM Base;

        -- ValorForecast según si el mes tiene ejecución real (#MesesConReal):
        --   Mes CON real:  AcumValor[1..M]       + Ppto[M+1..12]
        --   Mes SIN real:  AcumValorFuturo[1..M] + Ppto[M+1..12]
        -- Se usa la suma corrida de ValorFuturo (ya normalizado a variación) y no #ValoresFuturoAcum,
        -- que para filas de Balance llega como saldo acumulado (magnitud no comparable).
        -- Resultado final: se persiste en la tabla física y se devuelve desde ella.
        EXEC @rc = sp_getapplock @Resource = @LockPersist, @LockMode = 'Exclusive', @LockOwner = 'Session', @LockTimeout = 600000; IF @rc >= 0 SET @Persist = 1;
            DELETE FROM dbo.ModeloFlujoCaja WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario;

        ;WITH Acums AS (
            SELECT FC.*,
                   SUM(FC.ValorFuturo) OVER (PARTITION BY FC.Año, FC.Id ORDER BY FC.Mes ROWS UNBOUNDED PRECEDING) AS AcumValorFuturo
            FROM #FinalCalc FC
        )
        -- Resultado final. IdEscenario va primero (mismo criterio que el resto de SP de modelo).
        INSERT INTO dbo.ModeloFlujoCaja (IdEmpresa, IdEscenario, IdUsuario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor,
                                         ValorAcumulado, ValorFuturo, ValorFuturoAcumulado, ValorForecast,
                                         ValorPresupuesto, ValorPresupuestoAcumulado)
        SELECT @IdEmpresa, @IdEscenario, @IdUsuario, A.Año, A.Mes, A.Id AS Ord, A.CuentaPUC, A.Descripcion, A.Valor,
               A.AcumValor AS ValorAcumulado,
               A.ValorFuturo,
               A.AcumValorFuturo AS ValorFuturoAcumulado,
               CASE WHEN A.Año = @Año
                    THEN CASE WHEN MR.Mes IS NOT NULL
                              THEN ISNULL(A.AcumValor, 0)
                              ELSE ISNULL(A.AcumValorFuturo, 0)
                         END
                       + ISNULL(A.TotalPpto, 0) - ISNULL(A.AcumPpto, 0)
                    ELSE 0 END AS ValorForecast,
               A.ValorPresupuesto,
               A.AcumPpto AS ValorPresupuestoAcumulado
        FROM Acums A
            LEFT JOIN #MesesConReal MR ON MR.Año = A.Año AND MR.Mes = A.Mes;

        SELECT IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, Valor,
               ValorAcumulado, ValorFuturo, ValorFuturoAcumulado, ValorForecast,
               ValorPresupuesto, ValorPresupuestoAcumulado
        FROM dbo.ModeloFlujoCaja
        WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario
        ORDER BY Año, Mes, Ord;

        --IF @Masivo = 0
        --    SELECT 1 AS CodMessage, 'Modelo Flujo de Caja de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;

        --EXEC dbo.sp_ModeloFlujoCaja 1, 1, 0, 1
        --EXEC dbo.sp_ModeloFlujoCaja 7, 1
        --EXEC dbo.sp_ModeloFlujoCaja 6, 1

    END TRY
    BEGIN CATCH
        SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
Fin:
    -- Siempre: libera el bloqueo de persistencia de esta ejecución raíz
    IF @Persist = 1 EXEC sp_releaseapplock @Resource = @LockPersist, @LockOwner = 'Session';
END
GO
