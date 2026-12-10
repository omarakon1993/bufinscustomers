CREATE PROCEDURE [dbo].[sp_ModeloLineasNegocio]
	@IdEmpresa INT, @IdUsuario INT, @Masivo TINYINT = 0, @IdEscenario TINYINT = 1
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

		IF NOT EXISTS (SELECT 1 FROM dbo.Ini_PYG WHERE IdEmpresa_Log = @IdEmpresa AND ISNULL(IdEscenario,1) = @IdEscenario)
		BEGIN
			SELECT 0 AS CodMessage, 'La empresa "' + ISNULL(@NombreEmpresa, '') + '" no tiene datos de plantilla cargados.' AS ErrorMessage;
			GOTO Fin;
		END

		IF NOT EXISTS (
			SELECT 1 FROM dbo.ConfigLineasNegocio CLN
				INNER JOIN dbo.ConfiguracionesEmpresas CE ON CE.Id = CLN.IdConfiguracion
			WHERE CE.IdEmpresa = @IdEmpresa
		)
		BEGIN
			SELECT 0 AS CodMessage, 'No hay líneas de negocio configuradas para la empresa "' + ISNULL(@NombreEmpresa, '') + '".' AS ErrorMessage;
			GOTO Fin;
		END

		-- Carga inicial filtrada por líneas configuradas para la empresa
		CREATE TABLE #PYGIni (Tabla VARCHAR(200), Cuenta VARCHAR(200), LineaNegocio VARCHAR(200), LineaVenta VARCHAR(100), NuevoSaldo MONEY, Año INT, Mes INT);

		INSERT INTO #PYGIni (Tabla, Cuenta, LineaNegocio, LineaVenta, NuevoSaldo, Año, Mes)
		SELECT 'Z_PYGDetallado', I.Cuenta, I.LineaNegocio, ISNULL(LTRIM(RTRIM(I.Tipo)), ''), ISNULL(I.NuevoSaldo, 0), TRY_CAST(I.Año AS INT), TRY_CAST(I.Mes AS INT)
		FROM dbo.Ini_PYG I
			INNER JOIN dbo.ConfigLineasNegocio        CLN ON CLN.NombreLinea = I.LineaNegocio
			INNER JOIN dbo.ConfiguracionesEmpresas CE  ON CE.Id = CLN.IdConfiguracion AND CE.IdEmpresa = @IdEmpresa
		WHERE I.IdEmpresa_Log = @IdEmpresa AND ISNULL(I.IdEscenario,1) = @IdEscenario
			AND I.LineaNegocio IS NOT NULL AND I.LineaNegocio <> '';

		IF NOT EXISTS (SELECT 1 FROM #PYGIni)
		BEGIN
			SELECT 0 AS CodMessage, 'No hay datos con Línea de Negocio para la empresa "' + ISNULL(@NombreEmpresa, '') + '".' AS ErrorMessage;
			GOTO Fin;
		END

		-- Soporta el UPDATE de signo y el JOIN de Detalle (ambos por Tabla+Cuenta)
		CREATE NONCLUSTERED INDEX IX_PYGIni ON #PYGIni (Tabla, Cuenta) INCLUDE (LineaNegocio, LineaVenta, NuevoSaldo, Año, Mes);

		-- Aplica cambio de signo según REL_PYG
		UPDATE P SET P.NuevoSaldo = CASE WHEN UPPER(R.Signo) = 'CAMBIAR SIGNO' THEN ISNULL(P.NuevoSaldo, 0) * -1 ELSE ISNULL(P.NuevoSaldo, 0) END
		FROM #PYGIni P
			INNER JOIN dbo.REL_PYG R ON R.CuentaPUC_Calc = P.Cuenta AND R.Tabla = P.Tabla
		WHERE R.Tipo IS NULL OR UPPER(R.Tipo) NOT IN ('CALCULO', 'CALCULO SQL');

		-- Grilla Año × Mes × Línea con saldo real y acumulado.
		-- Se excluyen siempre las filas de tipo Cálculo de REL_PYG.
		-- Resultado final: se persiste en la tabla física y se devuelve desde ella.
		EXEC @rc = sp_getapplock @Resource = @LockPersist, @LockMode = 'Exclusive', @LockOwner = 'Session', @LockTimeout = 600000; IF @rc >= 0 SET @Persist = 1;
            DELETE FROM dbo.ModeloLineasNegocio WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario;

		;WITH
		Meses     AS (SELECT Mes FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) AS M(Mes)),
		Años       AS (SELECT DISTINCT Año FROM #PYGIni WHERE Año IS NOT NULL),
		LineasNeg AS (SELECT DISTINCT LineaNegocio, LineaVenta FROM #PYGIni),
		Cuentas AS (
			SELECT Y.Año, LN.LineaNegocio, LN.LineaVenta, MAX(R.Id) AS Ord, R.CuentaPUC, R.Descripcion
			FROM dbo.REL_PYG R CROSS JOIN Años Y CROSS JOIN LineasNeg LN
			WHERE R.Tipo IS NULL OR UPPER(R.Tipo) NOT IN ('CALCULO', 'CALCULO SQL')
			GROUP BY Y.Año, LN.LineaNegocio, LN.LineaVenta, R.CuentaPUC, R.Descripcion),
		Detalle AS (
			SELECT P.Año, P.Mes, P.LineaNegocio, P.LineaVenta, R.CuentaPUC, R.Descripcion, SUM(ISNULL(P.NuevoSaldo, 0)) AS Valor
			FROM dbo.REL_PYG R
				INNER JOIN #PYGIni P ON R.CuentaPUC_Calc = P.Cuenta AND R.Tabla = P.Tabla
			WHERE (R.Tipo IS NULL OR UPPER(R.Tipo) NOT IN ('CALCULO', 'CALCULO SQL')) AND P.Año IS NOT NULL
			GROUP BY P.Año, P.Mes, P.LineaNegocio, P.LineaVenta, R.CuentaPUC, R.Descripcion)
		INSERT INTO dbo.ModeloLineasNegocio (IdEmpresa, IdEscenario, IdUsuario, Año, Mes, Ord, CuentaPUC, Descripcion, DescripcionCompleta, LineaNegocio, LineaVenta, Valor, ValorAcumulado)
		SELECT @IdEmpresa, @IdEscenario, @IdUsuario, C.Año, M.Mes, C.Ord, C.CuentaPUC,
				  RTRIM(C.Descripcion) AS Descripcion,
				  -- Descripcion + Línea de negocio + Línea de venta
				  RTRIM(C.Descripcion) + ' ' + C.LineaNegocio + CASE WHEN C.LineaVenta <> '' THEN ' ' + C.LineaVenta ELSE '' END AS DescripcionCompleta,
				  C.LineaNegocio,
				  C.LineaVenta,
				  ISNULL(D.Valor, 0) AS Valor,
				  SUM(ISNULL(D.Valor, 0)) OVER (
					  PARTITION BY C.Año, C.CuentaPUC, C.LineaNegocio, C.LineaVenta
					  ORDER BY M.Mes ROWS UNBOUNDED PRECEDING
				  ) AS ValorAcumulado
		FROM Cuentas C CROSS JOIN Meses M
			LEFT JOIN Detalle D ON C.Año = D.Año AND C.CuentaPUC = D.CuentaPUC
								AND C.Descripcion = D.Descripcion AND C.LineaNegocio = D.LineaNegocio
								AND C.LineaVenta = D.LineaVenta AND M.Mes = D.Mes;

		SELECT IdEscenario, Año, Mes, Ord, CuentaPUC, Descripcion, DescripcionCompleta, LineaNegocio, LineaVenta, Valor, ValorAcumulado
		FROM dbo.ModeloLineasNegocio
		WHERE IdEmpresa = @IdEmpresa AND IdEscenario = @IdEscenario
		ORDER BY Año, Mes, Ord, DescripcionCompleta;

		--IF @Masivo = 0
		--	SELECT 1 AS CodMessage, 'Modelo Líneas de Negocio de "' + ISNULL(@NombreEmpresa, '') + '" ejecutado correctamente.' AS ErrorMessage;

		--EXEC dbo.sp_ModeloLineasNegocio 1, 1, 0, 1
		--EXEC dbo.sp_ModeloLineasNegocio 7, 1

	END TRY
	BEGIN CATCH
		SELECT 0 AS CodMessage, ERROR_MESSAGE() AS ErrorMessage;
	END CATCH
Fin:
    -- Siempre: libera el bloqueo de persistencia de esta ejecución raíz
    IF @Persist = 1 EXEC sp_releaseapplock @Resource = @LockPersist, @LockOwner = 'Session';
END
GO
