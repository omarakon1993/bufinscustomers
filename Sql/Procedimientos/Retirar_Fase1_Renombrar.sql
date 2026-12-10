-- Migracion de SP a codigo, FASE 1 (sp_Obtener*). EJECUCION MANUAL en SSMS sobre la BD bufinscustomers.
-- Los 10 SP fueron reemplazados por consultas en Helpers/ConsultasBase.cs y ya ninguna parte del codigo ni de la BD los llama.
-- PRECONDICION: la version con la fase 1 ya esta PUBLICADA en produccion y probada (menu lateral, gestor de permisos,
-- empresas, reportes, usuarios, configuracion por empresa, auditoria de cargues, Home). Con la version anterior publicada, esto la rompe.
-- Orden:  1) Retirar_Fase1_Renombrar.sql  ->  probar y observar unos dias  ->  2) Retirar_Fase1_Eliminar.sql (definitivo).
-- Si algo falla despues de renombrar: Retirar_Fase1_Revertir.sql deja todo como estaba (las definiciones tambien estan en Sql/Procedimientos/).
-- PASO 1 (reversible): renombra cada SP a zz_<nombre>. Si el SP no existe (ya renombrado) lo omite.

IF OBJECT_ID(N'dbo.sp_ObtenerAlertasHome', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerAlertasHome', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerAlertasHome', N'zz_sp_ObtenerAlertasHome';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerAuditoriaCarguesPorEmpresa', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerAuditoriaCarguesPorEmpresa', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerAuditoriaCarguesPorEmpresa', N'zz_sp_ObtenerAuditoriaCarguesPorEmpresa';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerCodigosPermisosUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerCodigosPermisosUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerCodigosPermisosUsuario', N'zz_sp_ObtenerCodigosPermisosUsuario';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerConfiguracionPorEmpresa', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerConfiguracionPorEmpresa', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerConfiguracionPorEmpresa', N'zz_sp_ObtenerConfiguracionPorEmpresa';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerEmpresas', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerEmpresas', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerEmpresas', N'zz_sp_ObtenerEmpresas';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerMenuUsuario', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerMenuUsuario', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerMenuUsuario', N'zz_sp_ObtenerMenuUsuario';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerModelosEjecucion', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerModelosEjecucion', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerModelosEjecucion', N'zz_sp_ObtenerModelosEjecucion';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerOpcionesMenuUsuarioConEstado', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerOpcionesMenuUsuarioConEstado', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerOpcionesMenuUsuarioConEstado', N'zz_sp_ObtenerOpcionesMenuUsuarioConEstado';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerReportes', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerReportes', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerReportes', N'zz_sp_ObtenerReportes';
GO
IF OBJECT_ID(N'dbo.sp_ObtenerUsuarios', N'P') IS NOT NULL AND OBJECT_ID(N'dbo.zz_sp_ObtenerUsuarios', N'P') IS NULL
    EXEC sp_rename N'dbo.sp_ObtenerUsuarios', N'zz_sp_ObtenerUsuarios';
GO

-- Verificacion: debe listar los 10 con prefijo zz_ y ninguno sin prefijo.
SELECT name FROM sys.procedures WHERE name LIKE N'%sp_Obtener%' ORDER BY name;
