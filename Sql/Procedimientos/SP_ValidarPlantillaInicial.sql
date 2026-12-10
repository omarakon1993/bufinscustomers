CREATE PROCEDURE [dbo].[SP_ValidarPlantillaInicial]
    @IdUsuario INT = 0
AS
BEGIN
    BEGIN TRY
        CREATE TABLE #Errores (
            CodMessage INT,
            TypeMessage NVARCHAR(50),
            ErrorMessage NVARCHAR(255)
        );

        DECLARE @IdEmpresa INT;
        SELECT @IdEmpresa = IdEmpresa FROM dbo.Usuarios WHERE Id = @IdUsuario;

        IF @IdEmpresa IS NULL
        BEGIN
            INSERT INTO #Errores
            SELECT 0, 'Catch Error', 'No se pudo determinar la empresa del usuario.';
            GOTO FIN_PROCESO;
        END

        ----------------------------------------
        -- Validaciones sobre tablas fijas
        ----------------------------------------

        -- Validación Año Ejecución
        IF OBJECT_ID('dbo.Z_AñoEjecución') IS NOT NULL
        BEGIN
            INSERT INTO #Errores
            SELECT 0, 'Catch Error',
                   CONCAT('Z_AñoEjecución - Año inválido: "', [AÑOACTUAL],
                          '". Debe ser el año actual (', YEAR(GETDATE()), ') sin puntos.')
            FROM dbo.Z_AñoEjecución
            WHERE IdEmpresa = @IdEmpresa AND IdUsuario = @IdUsuario
              AND (TRY_CAST([AÑOACTUAL] AS INT) IS NULL OR [AÑOACTUAL] <> YEAR(GETDATE()));
        END

        -- Validación Empresas
        IF OBJECT_ID('dbo.Z_Empresas') IS NOT NULL
        BEGIN
            INSERT INTO #Errores
            SELECT 0, 'Catch Error',
                   CONCAT('Z_Empresas - Nombre de empresa inválido: "', Z.EMPRESA,
                          '". No se encuentra en la lista de empresas registradas.')
            FROM dbo.Z_Empresas Z
            LEFT JOIN dbo.Empresas E ON LTRIM(RTRIM(Z.EMPRESA)) = LTRIM(RTRIM(E.EmpNombre))
            WHERE Z.IdEmpresa = @IdEmpresa AND Z.IdUsuario = @IdUsuario
              AND E.EmpNombre IS NULL;
        END

        -- Validación Ajuste1
        IF OBJECT_ID('dbo.Z_Ajuste1') IS NOT NULL
        BEGIN
            INSERT INTO #Errores
            SELECT 0, 'Catch Error',
                   CONCAT('Z_Ajuste1 - Valor inválido: "', AJUSTE1,
                          '". Valores válidos: Ebitda, No Ebitda.')
            FROM dbo.Z_Ajuste1
            WHERE IdEmpresa = @IdEmpresa AND IdUsuario = @IdUsuario
              AND UPPER(LTRIM(RTRIM(AJUSTE1))) NOT IN ('EBITDA', 'NO EBITDA');
        END

        -- Validación Ajuste2
        IF OBJECT_ID('dbo.Z_Ajuste2') IS NOT NULL
        BEGIN
            INSERT INTO #Errores
            SELECT 0, 'Catch Error',
                   CONCAT('Z_Ajuste2 - Valor inválido: "', AJUSTE2,
                          '". Valores válidos: GASTOS FIJOS, VARIABLES, OTROS GASTOS.')
            FROM dbo.Z_Ajuste2
            WHERE IdEmpresa = @IdEmpresa AND IdUsuario = @IdUsuario
              AND UPPER(LTRIM(RTRIM(AJUSTE2))) NOT IN ('GASTOS FIJOS', 'VARIABLES', 'OTROS GASTOS');
        END

        ----------------------------------------
        -- Resultado Final
        ----------------------------------------
        FIN_PROCESO:
        IF EXISTS (SELECT 1 FROM #Errores)
        BEGIN
            SELECT CodMessage, TypeMessage, ErrorMessage FROM #Errores;
        END
        ELSE
        BEGIN
            SELECT 1 AS CodMessage, 'Success' AS TypeMessage, 'Datos importados correctamente.' AS ErrorMessage;
        END

        DROP TABLE #Errores;
    END TRY
    BEGIN CATCH
        SELECT 0 AS CodMessage, 'Catch Error' AS TypeMessage, ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
END
GO
