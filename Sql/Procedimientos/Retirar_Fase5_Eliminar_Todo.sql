-- Migracion de SP a codigo, FASE 5 (cierre). EJECUCION MANUAL en SSMS sobre la BD bufinscustomers.
-- Elimina DEFINITIVAMENTE los SP ya migrados (fases 1 a 4) que quedaron renombrados con prefijo zz_. Equivale a ejecutar los 4 Retirar_FaseN_Eliminar.sql.
-- PRECONDICION: la version con las fases 1-4 esta publicada, los zz_ llevan varios dias renombrados y sin errores en el log de la aplicacion.
-- Las definiciones quedan respaldadas en Sql/Procedimientos/<sp>.sql (para recrearlos solo hay que ejecutar ese archivo).
-- NO elimina: sp_Modelo* (siguen vivos), sp_ValidarCargueStaging y sp_ConfirmarCargueStaging (paridad Excel<->API) ni zz_sp_ValidarCargueStaging_Backup (copia de seguridad del SP de validacion).

IF OBJECT_ID(N'dbo.zz_SP_EditarUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_SP_EditarUsuario;
GO
IF OBJECT_ID(N'dbo.zz_SP_RegistrarUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_SP_RegistrarUsuario;
GO
IF OBJECT_ID(N'dbo.zz_SP_ValidarPlantillaInicial', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_SP_ValidarPlantillaInicial;
GO
IF OBJECT_ID(N'dbo.zz_sp_ActualizarOrdenConfiguracion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ActualizarOrdenConfiguracion;
GO
IF OBJECT_ID(N'dbo.zz_sp_AgregarItemConfiguracion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_AgregarItemConfiguracion;
GO
IF OBJECT_ID(N'dbo.zz_sp_CambiarClaveUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_CambiarClaveUsuario;
GO
IF OBJECT_ID(N'dbo.zz_sp_EditarEmpresa', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EditarEmpresa;
GO
IF OBJECT_ID(N'dbo.zz_sp_EditarReporte', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EditarReporte;
GO
IF OBJECT_ID(N'dbo.zz_sp_EliminarEmpresa', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EliminarEmpresa;
GO
IF OBJECT_ID(N'dbo.zz_sp_EliminarItemConfiguracion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EliminarItemConfiguracion;
GO
IF OBJECT_ID(N'dbo.zz_sp_EliminarReporte', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EliminarReporte;
GO
IF OBJECT_ID(N'dbo.zz_sp_EliminarUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_EliminarUsuario;
GO
IF OBJECT_ID(N'dbo.zz_sp_GuardarConfiguracionBasica', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_GuardarConfiguracionBasica;
GO
IF OBJECT_ID(N'dbo.zz_sp_GuardarImagenUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_GuardarImagenUsuario;
GO
IF OBJECT_ID(N'dbo.zz_sp_InicializarSupuestosBalancePpto', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_InicializarSupuestosBalancePpto;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerAlertasHome', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerAlertasHome;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerAuditoriaCarguesPorEmpresa', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerAuditoriaCarguesPorEmpresa;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerCodigosPermisosUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerCodigosPermisosUsuario;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerConfiguracionPorEmpresa', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerConfiguracionPorEmpresa;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerEmpresas', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerEmpresas;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerMenuUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerMenuUsuario;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerModelosEjecucion', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerModelosEjecucion;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerOpcionesMenuUsuarioConEstado', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerOpcionesMenuUsuarioConEstado;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerReportes', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerReportes;
GO
IF OBJECT_ID(N'dbo.zz_sp_ObtenerUsuarios', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_ObtenerUsuarios;
GO
IF OBJECT_ID(N'dbo.zz_sp_RegistrarEmpresa', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_RegistrarEmpresa;
GO
IF OBJECT_ID(N'dbo.zz_sp_RegistrarReporte', N'P') IS NOT NULL DROP PROCEDURE dbo.zz_sp_RegistrarReporte;
GO

-- Verificacion: solo deben quedar los sp_Modelo*, sp_ValidarCargueStaging, sp_ConfirmarCargueStaging y zz_sp_ValidarCargueStaging_Backup.
SELECT name FROM sys.procedures WHERE name NOT LIKE N'sp[_]Modelo%' ORDER BY name;
