-- Migracion de SP a codigo, FASE 3 (configuracion por empresa y supuestos del balance ppto). EJECUCION MANUAL en SSMS sobre la BD bufinscustomers.
-- Los 5 SP fueron reemplazados por ConfiguracionEmpresaService y SupuestosBalancePptoService (Helpers/ComandosBase.cs) y ya nada del codigo los llama.
-- PRECONDICION: la version con la fase 3 ya esta PUBLICADA en produccion. Con la version anterior publicada, renombrar rompe la configuracion de empresa, el cierre de anio y la creacion de empresas.
-- Orden: 1) Retirar_Fase3_Renombrar.sql -> probar y observar unos dias -> 2) Retirar_Fase3_Eliminar.sql (definitivo).
-- Si algo falla despues de renombrar: Retirar_Fase3_Revertir.sql deja todo como estaba.
-- PASO 2 (DEFINITIVO, solo tras observar): elimina los zz_. Las definiciones quedan respaldadas en Sql/Procedimientos/<sp>.sql.

IF OBJECT_ID(N'dbo.zz_sp_ActualizarOrdenConfiguracion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ActualizarOrdenConfiguracion;
GO
IF OBJECT_ID(N'dbo.zz_sp_AgregarItemConfiguracion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_AgregarItemConfiguracion;
GO
IF OBJECT_ID(N'dbo.zz_sp_EliminarItemConfiguracion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EliminarItemConfiguracion;
GO
IF OBJECT_ID(N'dbo.zz_sp_GuardarConfiguracionBasica', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_GuardarConfiguracionBasica;
GO
IF OBJECT_ID(N'dbo.zz_sp_InicializarSupuestosBalancePpto', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_InicializarSupuestosBalancePpto;
GO

-- Verificacion: no debe salir ninguno.
SELECT name FROM sys.procedures WHERE name IN (N'sp_ActualizarOrdenConfiguracion',N'sp_AgregarItemConfiguracion',N'sp_EliminarItemConfiguracion',N'sp_GuardarConfiguracionBasica',N'sp_InicializarSupuestosBalancePpto',N'zz_sp_ActualizarOrdenConfiguracion',N'zz_sp_AgregarItemConfiguracion',N'zz_sp_EliminarItemConfiguracion',N'zz_sp_GuardarConfiguracionBasica',N'zz_sp_InicializarSupuestosBalancePpto') ORDER BY name;
