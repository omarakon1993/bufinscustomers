-- Retiro del SP sin uso (copia de seguridad de sp_ValidarCargueStaging). Ningún código lo llama.
-- Su definición queda respaldada en Sql/Procedimientos/sp_ValidarCargueStaging_Backup.sql.
-- EJECUCIÓN MANUAL, tras confirmar. Paso reversible: primero renombrar, luego (días después) borrar.
-- Paso 1 (reversible):
EXEC sp_rename 'dbo.sp_ValidarCargueStaging_Backup', 'zz_sp_ValidarCargueStaging_Backup';
GO
-- Paso 2 (definitivo, solo después de unos días sin novedades):
-- DROP PROCEDURE dbo.zz_sp_ValidarCargueStaging_Backup;
-- GO
