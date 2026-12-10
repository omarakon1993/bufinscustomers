CREATE PROCEDURE dbo.sp_InicializarSupuestosBalancePpto
    @IdEmpresa INT, @IdUsuario INT = NULL, @Filas INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @Filas = 0;
    IF EXISTS (SELECT 1 FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @IdEmpresa) RETURN;  -- ya tiene

    -- Plantilla por defecto: BUFINS (IdEmpresa = 5)
    DECLARE @ref INT =
        CASE WHEN @IdEmpresa <> 5 AND EXISTS (SELECT 1 FROM dbo.Rel_BalancePpto WHERE IdEmpresa = 5)
             THEN 5
             ELSE (SELECT TOP 1 IdEmpresa FROM dbo.Rel_BalancePpto
                   WHERE IdEmpresa <> @IdEmpresa ORDER BY IdEmpresa)
        END;
    IF @ref IS NULL RETURN;

    DECLARE @cols NVARCHAR(MAX) = STUFF((
        SELECT ', ' + QUOTENAME(c.COLUMN_NAME)
        FROM   INFORMATION_SCHEMA.COLUMNS c
        WHERE  c.TABLE_NAME = 'Rel_BalancePpto' AND c.TABLE_SCHEMA = 'dbo'
          AND  c.COLUMN_NAME NOT IN ('IdEmpresa','IdUsuarioCarga','FechaCarga','IdUsuarioModificacion','FechaModificacion','Valor')
          AND  COLUMNPROPERTY(OBJECT_ID('dbo.Rel_BalancePpto'), c.COLUMN_NAME, 'IsIdentity') = 0
          AND  COLUMNPROPERTY(OBJECT_ID('dbo.Rel_BalancePpto'), c.COLUMN_NAME, 'IsComputed') = 0
        ORDER BY c.ORDINAL_POSITION
        FOR XML PATH('')), 1, 2, '');

    DECLARE @sql NVARCHAR(MAX) =
        N'INSERT INTO dbo.Rel_BalancePpto (' + @cols + N', Valor, IdEmpresa, IdUsuarioCarga, FechaCarga)
          SELECT ' + @cols + N', NULL, @e, @u, GETDATE()
          FROM   dbo.Rel_BalancePpto WHERE IdEmpresa = @ref;
          SET @n = @@ROWCOUNT;';
    EXEC sp_executesql @sql, N'@e INT, @u INT, @ref INT, @n INT OUTPUT',
         @e = @IdEmpresa, @u = @IdUsuario, @ref = @ref, @n = @Filas OUTPUT;
END
GO
