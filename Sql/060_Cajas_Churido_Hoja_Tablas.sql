/* ============================================================================
   060_Cajas_Churido_Hoja_Tablas.sql
   Informe de cajas (Churido & Ucrania): hoja de cargue personalizada Z_Cajas_Churido
   - Crea dbo.Ini_Cajas_Churido y dbo.Staging_Ini_Cajas_Churido (convención del gestor de hojas).
   - Registra la hoja en dbo.CargueHojas (PERSONALIZADA) y la asigna a Churido (6) y Ucrania (8).
   Idempotente: se puede ejecutar más de una vez. Compatible con SQL Server 2012.
   Ejecutar ANTES de 061 (menú) y 062 (carga inicial).
   Columnas de negocio (las del Excel de cargue, hoja Z_Cajas_Churido):
     Empresa | TipoCaja | Año | Mes (1-12) | CajasUnd | Cajas20Kg | ValorCajas (COP) | TrmPromMes
   ============================================================================ */
SET NOCOUNT ON;
GO

IF OBJECT_ID(N'dbo.Ini_Cajas_Churido', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.[Ini_Cajas_Churido] (
        [Empresa]    VARCHAR(100)  NULL,
        [TipoCaja]   VARCHAR(200)  NULL,
        [Año]        VARCHAR(10)   NULL,
        [Mes]        VARCHAR(10)   NULL,
        [CajasUnd]   DECIMAL(18,2) NULL,
        [Cajas20Kg]  DECIMAL(18,2) NULL,
        [ValorCajas] DECIMAL(18,2) NULL,
        [TrmPromMes] DECIMAL(18,2) NULL,
        [Llave] VARCHAR(500) NULL,
        [IdEmpresa_Log] INT NULL,
        [IdUsuarioCargue_Log] INT NULL,
        [FechaCargue_Log] DATETIME NULL,
        [Historico_Log] TINYINT NOT NULL CONSTRAINT [DF_Ini_Cajas_Churido_Historico] DEFAULT (0),
        [IdUsuarioEjecucion_Log] INT NULL,
        [FechaEjecucion_Log] DATETIME NULL,
        [Observacion_Log] VARCHAR(500) NULL,
        [IdEscenario] TINYINT NOT NULL CONSTRAINT [DF_Ini_Cajas_Churido_Escenario] DEFAULT (1),
        CONSTRAINT [FK_Ini_Cajas_Churido_Escenario] FOREIGN KEY ([IdEscenario]) REFERENCES dbo.[Escenarios] ([Id])
    );
    CREATE NONCLUSTERED INDEX [IX_Ini_Cajas_Churido_Empresa_Anio_Escenario]
        ON dbo.[Ini_Cajas_Churido] ([IdEmpresa_Log], [Año], [IdEscenario], [Historico_Log]);
END
GO

IF OBJECT_ID(N'dbo.Staging_Ini_Cajas_Churido', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.[Staging_Ini_Cajas_Churido] (
        [Empresa]    VARCHAR(100)  NULL,
        [TipoCaja]   VARCHAR(200)  NULL,
        [Año]        VARCHAR(10)   NULL,
        [Mes]        VARCHAR(10)   NULL,
        [CajasUnd]   DECIMAL(18,2) NULL,
        [Cajas20Kg]  DECIMAL(18,2) NULL,
        [ValorCajas] DECIMAL(18,2) NULL,
        [TrmPromMes] DECIMAL(18,2) NULL,
        [Llave] VARCHAR(500) NULL,
        [IdEmpresa_Log] INT NULL,
        [IdUsuarioCargue_Log] INT NULL,
        [FechaCargue_Log] DATETIME NULL,
        [Historico_Log] TINYINT NOT NULL,
        [IdEscenario] TINYINT NOT NULL,
        [IdLote] BIGINT NOT NULL CONSTRAINT [DF_Staging_Ini_Cajas_Churido_IdLote] DEFAULT (0),
        [NumeroFilaExcel] INT NULL,
        CONSTRAINT [FK_Staging_Ini_Cajas_Churido_Lote] FOREIGN KEY ([IdLote]) REFERENCES dbo.[CarguesLotes] ([IdLote]) ON DELETE CASCADE
    );
    CREATE NONCLUSTERED INDEX [IX_Staging_Ini_Cajas_Churido_Lote] ON dbo.[Staging_Ini_Cajas_Churido] ([IdLote]);
END
GO

-- Catálogo de hojas de cargue (Gestor de hojas): hoja personalizada para Churido (6) y Ucrania (8).
IF NOT EXISTS (SELECT 1 FROM dbo.CargueHojas WHERE NombreHoja = N'Z_Cajas_Churido')
BEGIN
    INSERT INTO dbo.CargueHojas (NombreHoja, TablaIni, Descripcion, Alcance, Activo, Orden, Origen, FechaCreacion, VigenteDesde)
    VALUES (N'Z_Cajas_Churido', N'Ini_Cajas_Churido', N'Cajas vendidas por tipo de caja, mes y empresa (cajas, valor COP y TRM)',
            N'PERSONALIZADA', 1, 110, N'EXISTENTE', GETDATE(), GETDATE());
END
GO

DECLARE @IdHoja INT = (SELECT IdHoja FROM dbo.CargueHojas WHERE NombreHoja = N'Z_Cajas_Churido');
INSERT INTO dbo.CargueHojasEmpresas (IdHoja, IdEmpresa, Activo, FechaAsignacion)
SELECT @IdHoja, e.EmpId, 1, GETDATE()
FROM dbo.Empresas e
WHERE e.EmpId IN (6, 8)
  AND NOT EXISTS (SELECT 1 FROM dbo.CargueHojasEmpresas x WHERE x.IdHoja = @IdHoja AND x.IdEmpresa = e.EmpId);
GO

SELECT h.IdHoja, h.NombreHoja, h.TablaIni, h.Alcance, he.IdEmpresa
FROM dbo.CargueHojas h LEFT JOIN dbo.CargueHojasEmpresas he ON he.IdHoja = h.IdHoja
WHERE h.NombreHoja = N'Z_Cajas_Churido';
GO
