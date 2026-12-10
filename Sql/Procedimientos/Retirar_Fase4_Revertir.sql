-- Migracion de SP a codigo, FASE 4 (SP_ValidarPlantillaInicial). EJECUCION MANUAL en SSMS sobre la BD bufinscustomers.
-- Reemplazado por CargueOrquestadorService.EjecutarValidacionDatos (Helpers/ComandosBase.cs) y ya nada del codigo lo llama.
-- PRECONDICION: la version con la fase 4 ya esta PUBLICADA en produccion (sin ella, confirmar un cargue de ejecucion mostraria un aviso de validacion no disponible).
-- Orden: 1) Retirar_Fase4_Renombrar.sql -> probar y observar unos dias -> 2) Retirar_Fase4_Eliminar.sql (definitivo). Revertir: Retirar_Fase4_Revertir.sql.
-- REVERSA del paso 1.

IF OBJECT_ID(N'dbo.zz_SP_ValidarPlantillaInicial', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.SP_ValidarPlantillaInicial', N'P') IS NULL
    EXEC sp_rename N'dbo.zz_SP_ValidarPlantillaInicial', N'SP_ValidarPlantillaInicial';
GO

-- Verificacion: debe salir SP_ValidarPlantillaInicial.
SELECT name FROM sys.procedures WHERE name IN (N'SP_ValidarPlantillaInicial', N'zz_SP_ValidarPlantillaInicial') ORDER BY name;
