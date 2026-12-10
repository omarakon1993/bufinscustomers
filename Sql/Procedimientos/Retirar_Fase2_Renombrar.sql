-- Migracion de SP a codigo, FASE 2 (altas/ediciones/bajas de empresas, reportes y usuarios). EJECUCION MANUAL en SSMS sobre la BD bufinscustomers.
-- Los 11 SP fueron reemplazados por servicios (EmpresaService, ReportesService, UsuarioService) y ya nada del codigo los llama.
-- PRECONDICION: la version con la fase 2 ya esta PUBLICADA en produccion. Con la version anterior publicada, renombrar rompe crear/editar/eliminar.
-- Orden: 1) Retirar_Fase2_Renombrar.sql -> probar y observar unos dias -> 2) Retirar_Fase2_Eliminar.sql (definitivo).
-- Si algo falla despues de renombrar: Retirar_Fase2_Revertir.sql deja todo como estaba.
-- PASO 1 (reversible): renombra cada SP a zz_<nombre>.

IF OBJECT_ID(N'dbo.sp_CambiarClaveUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_CambiarClaveUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_CambiarClaveUsuario', N'zz_sp_CambiarClaveUsuario';
GO
IF OBJECT_ID(N'dbo.SP_EditarUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_SP_EditarUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.SP_EditarUsuario', N'zz_SP_EditarUsuario';
GO
IF OBJECT_ID(N'dbo.sp_EditarEmpresa', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_EditarEmpresa', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_EditarEmpresa', N'zz_sp_EditarEmpresa';
GO
IF OBJECT_ID(N'dbo.sp_EditarReporte', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_EditarReporte', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_EditarReporte', N'zz_sp_EditarReporte';
GO
IF OBJECT_ID(N'dbo.sp_EliminarEmpresa', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_EliminarEmpresa', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_EliminarEmpresa', N'zz_sp_EliminarEmpresa';
GO
IF OBJECT_ID(N'dbo.sp_EliminarReporte', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_EliminarReporte', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_EliminarReporte', N'zz_sp_EliminarReporte';
GO
IF OBJECT_ID(N'dbo.sp_EliminarUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_EliminarUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_EliminarUsuario', N'zz_sp_EliminarUsuario';
GO
IF OBJECT_ID(N'dbo.sp_GuardarImagenUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_GuardarImagenUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_GuardarImagenUsuario', N'zz_sp_GuardarImagenUsuario';
GO
IF OBJECT_ID(N'dbo.sp_RegistrarEmpresa', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_RegistrarEmpresa', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_RegistrarEmpresa', N'zz_sp_RegistrarEmpresa';
GO
IF OBJECT_ID(N'dbo.sp_RegistrarReporte', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_RegistrarReporte', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_RegistrarReporte', N'zz_sp_RegistrarReporte';
GO
IF OBJECT_ID(N'dbo.SP_RegistrarUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_SP_RegistrarUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.SP_RegistrarUsuario', N'zz_SP_RegistrarUsuario';
GO

-- Verificacion: deben salir los 11 con prefijo zz_ y ninguno sin prefijo.
SELECT name FROM sys.procedures WHERE name IN (N'sp_CambiarClaveUsuario',N'SP_EditarUsuario',N'sp_EditarEmpresa',N'sp_EditarReporte',N'sp_EliminarEmpresa',N'sp_EliminarReporte',N'sp_EliminarUsuario',N'sp_GuardarImagenUsuario',N'sp_RegistrarEmpresa',N'sp_RegistrarReporte',N'SP_RegistrarUsuario',N'zz_sp_CambiarClaveUsuario',N'zz_SP_EditarUsuario',N'zz_sp_EditarEmpresa',N'zz_sp_EditarReporte',N'zz_sp_EliminarEmpresa',N'zz_sp_EliminarReporte',N'zz_sp_EliminarUsuario',N'zz_sp_GuardarImagenUsuario',N'zz_sp_RegistrarEmpresa',N'zz_sp_RegistrarReporte',N'zz_SP_RegistrarUsuario') ORDER BY name;
