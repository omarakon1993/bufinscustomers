/* ============================================================================
   061_Cajas_Churido_Menu.sql
   Opción de menú «Informe de cajas (Churido & Ucrania)» (INFORMES_CAJAS), personalizada
   para Churido (6) y Ucrania (8). Misma ubicación que el Informe histórico de precios
   (grupo/categoría de Informes). Idempotente. Compatible con SQL Server 2012.
   Después de ejecutarlo, dar el permiso a los usuarios en Configuración → Permisos
   (o el sidebar la mostrará solo a Super Admin y a quienes tengan el permiso).
   ============================================================================ */
SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.MenuOpciones WHERE Codigo = N'INFORMES_CAJAS')
BEGIN
    INSERT INTO dbo.MenuOpciones
        (Codigo, Nombre, NombreEN, Descripcion, Icono, Orden, Activo, Controller, Action, OrdenCategoria,
         SoloSuperAdmin, SoloAdminEmpresa, IdGrupo, IdCategoria, EsDestacado)
    SELECT N'INFORMES_CAJAS', N'Informe de cajas (Churido & Ucrania)', N'Boxes report (Churido & Ucrania)',
           N'Informe personalizado: cajas de 20 kg vendidas, precio promedio por caja e ingresos por tipo de caja, con variación y estacionalidad',
           N'fas fa-boxes-stacked', 16, 1, N'InformeCajas', N'Index', OrdenCategoria,
           0, 0, IdGrupo, IdCategoria, 0
    FROM dbo.MenuOpciones WHERE Codigo = N'INFORMES_HIST_PRECIOS';
END
GO

DECLARE @IdOpcion INT = (SELECT Id FROM dbo.MenuOpciones WHERE Codigo = N'INFORMES_CAJAS');
INSERT INTO dbo.MenuOpcionesEmpresas (IdMenuOpcion, IdEmpresa, FechaAsignacion)
SELECT @IdOpcion, e.EmpId, GETDATE()
FROM dbo.Empresas e
WHERE e.EmpId IN (6, 8)
  AND NOT EXISTS (SELECT 1 FROM dbo.MenuOpcionesEmpresas x WHERE x.IdMenuOpcion = @IdOpcion AND x.IdEmpresa = e.EmpId);
GO

SELECT o.Id, o.Codigo, o.Nombre, o.Controller, o.Action, o.IdGrupo, o.IdCategoria, me.IdEmpresa
FROM dbo.MenuOpciones o LEFT JOIN dbo.MenuOpcionesEmpresas me ON me.IdMenuOpcion = o.Id
WHERE o.Codigo = N'INFORMES_CAJAS';
GO
