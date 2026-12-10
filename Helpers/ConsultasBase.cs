namespace bufinscustomers.Helpers
{
    /// <summary>
    /// Consultas de lectura que antes vivían en procedimientos almacenados (migración de SP a código, fase 1).
    /// Cada texto es el SELECT del SP original, sin cambios de columnas ni de orden; las definiciones históricas
    /// están en la etiqueta git <c>sp-definiciones-archivo</c> (<c>Sql/Procedimientos/</c>). SQL compatible con SQL Server 2012.
    /// </summary>
    public static class ConsultasBase
    {
        // ── Empresas (antes sp_ObtenerEmpresas) ─────────────────────────────────────────────
        public const string Empresas =
            "SELECT EmpId, EmpNombre, EmpNit, EmpDireccion, EmpTelefono, EmpCorreo, EmpAbreviatura " +
            "FROM dbo.Empresas ORDER BY EmpNombre ASC";

        // ── Reportes (antes sp_ObtenerReportes) ─────────────────────────────────────────────
        public const string Reportes =
            "SELECT R.Id, R.IdEmpresa, R.Nombre, R.AñoInicial, R.AñoFinal, R.Descripcion, R.EnlaceHTML, E.EmpNombre AS NombreEmpresa " +
            "FROM dbo.Reportes R INNER JOIN dbo.Empresas E ON R.IdEmpresa = E.EmpId " +
            "ORDER BY E.EmpNombre, R.Nombre";

        // ── Modelos de ejecución activos (antes sp_ObtenerModelosEjecucion) ─────────────────
        public const string ModelosEjecucionActivos =
            "SELECT Id, Nombre, NombreSP, Descripcion, Icono, Orden " +
            "FROM [dbo].[ModelosEjecucion] WHERE Activo = 1 ORDER BY Orden ASC";

        // ── Usuarios con imagen (antes sp_ObtenerUsuarios) ──────────────────────────────────
        public const string Usuarios =
            "SELECT u.Id, u.Usuario, u.Clave, u.Nombre, u.Apellidos, u.Correo, u.Telefono, u.Admin, u.IdEmpresa, " +
            "ui.ImagenBase64, ui.TipoImagen, ui.NombreImagen " +
            "FROM Usuarios u LEFT JOIN UsuarioImagenes ui ON u.Id = ui.UsuarioId ORDER BY u.Id";

        // ── Auditoría de cargues (antes sp_ObtenerAuditoriaCarguesPorEmpresa; @IdEmpresa NULL = todas) ──
        public const string AuditoriaCargues =
            "SELECT Id, FechaCargue, IdUsuario, Usuario, IdEmpresa, NombreEmpresa, NombreArchivo " +
            "FROM dbo.AuditoriaCargues WHERE (@IdEmpresa IS NULL OR IdEmpresa = @IdEmpresa) ORDER BY FechaCargue DESC";

        // ── Permisos del usuario (antes sp_ObtenerCodigosPermisosUsuario; @IdUsuario) ───────
        public const string CodigosPermisosUsuario =
            "SELECT mo.Codigo FROM MenuOpciones mo " +
            "INNER JOIN UsuarioMenuPermisos ump ON mo.Id = ump.IdMenuOpcion " +
            "WHERE ump.IdUsuario = @IdUsuario AND mo.Activo = 1 AND mo.SoloSuperAdmin = 0";

        // ── Menú del sidebar (antes sp_ObtenerMenuUsuario) ──────────────────────────────────
        private const string MenuColumnas =
            "SELECT m.Id, m.Codigo, m.Nombre, m.NombreEN, m.Descripcion, m.Icono, m.Orden, " +
            "m.Controller, m.[Action], m.IdGrupo, m.IdCategoria, m.SoloSuperAdmin, m.SoloAdminEmpresa, m.EsDestacado, " +
            "g.Nombre AS NombreGrupo, g.NombreEN AS NombreGrupoEN, g.Icono AS IconoGrupo, " +
            "c.Nombre AS Categoria, c.NombreEN AS NombreCategoriaEN, c.Icono AS IconoCategoria, c.Orden AS OrdenCategoria " +
            "FROM [dbo].[MenuOpciones] m " +
            "LEFT JOIN [dbo].[GruposMenu] g ON m.IdGrupo = g.Id " +
            "LEFT JOIN [dbo].[CategoriasMenu] c ON COALESCE(g.IdCategoria, m.IdCategoria) = c.Id ";

        /// <summary>Super Admin (Admin = 2): todas las opciones activas. Sin parámetros.</summary>
        public const string MenuTodasActivas = MenuColumnas + "WHERE m.Activo = 1 ORDER BY c.Orden, m.Orden";

        /// <summary>Usuario normal / Admin de empresa: solo las opciones asignadas. Parámetro @IdUsuario.</summary>
        public const string MenuAsignadas =
            MenuColumnas + "JOIN [dbo].[UsuarioMenuPermisos] p ON m.Id = p.IdMenuOpcion AND p.IdUsuario = @IdUsuario " +
            "WHERE m.Activo = 1 ORDER BY c.Orden, m.Orden";

        // ── Gestor de permisos (antes sp_ObtenerOpcionesMenuUsuarioConEstado; @IdUsuario) ────
        public const string OpcionesMenuConEstado =
            "SELECT m.Id, m.Codigo, m.Nombre, m.Descripcion, m.Icono, m.Orden, m.Controller, m.[Action], m.IdGrupo, " +
            "m.SoloSuperAdmin, m.SoloAdminEmpresa, g.Nombre AS NombreGrupo, g.Icono AS IconoGrupo, " +
            "c.Nombre AS Categoria, c.Icono AS IconoCategoria, c.Orden AS OrdenCategoria, " +
            "CASE WHEN p.IdMenuOpcion IS NOT NULL THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS Asignado " +
            "FROM [dbo].[MenuOpciones] m " +
            "LEFT JOIN [dbo].[GruposMenu] g ON m.IdGrupo = g.Id " +
            "LEFT JOIN [dbo].[CategoriasMenu] c ON COALESCE(g.IdCategoria, m.IdCategoria) = c.Id " +
            "LEFT JOIN [dbo].[UsuarioMenuPermisos] p ON m.Id = p.IdMenuOpcion AND p.IdUsuario = @IdUsuario " +
            "WHERE m.Activo = 1 ORDER BY c.Orden, m.Orden";

        // ── Configuración por empresa (antes sp_ObtenerConfiguracionPorEmpresa; @IdEmpresa) ──
        // Un solo lote con 9 result sets (el 1.º, la configuración; los 8 siguientes solo si existe).
        public const string ConfiguracionPorEmpresa =
            "SET NOCOUNT ON; " +
            "DECLARE @IdConfiguracion INT; " +
            "SELECT @IdConfiguracion = Id FROM ConfiguracionesEmpresas WHERE IdEmpresa = @IdEmpresa; " +
            "SELECT c.Id, c.IdEmpresa, c.AnioEjecucion, c.SignoCreditos, c.Moneda, c.Unidad, " +
            "c.FechaCreacion, c.FechaModificacion, c.UsuarioModificacion, e.EmpNombre AS NombreEmpresa " +
            "FROM ConfiguracionesEmpresas c LEFT JOIN Empresas e ON c.IdEmpresa = e.EmpId WHERE c.IdEmpresa = @IdEmpresa; " +
            "IF @IdConfiguracion IS NULL RETURN; " +
            "SELECT Id, IdConfiguracion, NombreEmpresa, Orden FROM ConfigEmpresasConsolidar WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombrePais, Orden FROM ConfigPaises WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombreCategoria, Orden FROM ConfigCategorias WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombreTipo, Orden FROM ConfigTipos WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombreLinea, Orden FROM ConfigLineasNegocio WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombreAjuste, Orden FROM ConfigAjuste1 WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombreAjuste, Orden FROM ConfigAjuste2 WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden; " +
            "SELECT Id, IdConfiguracion, NombreAno, Orden FROM ConfigAnosHistoricos WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden";
    }
}
