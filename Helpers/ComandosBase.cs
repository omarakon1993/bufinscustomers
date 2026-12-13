namespace bufinscustomers.Helpers
{
    /// <summary>
    /// Sentencias de escritura que antes vivían en procedimientos almacenados (migración de SP a código, fase 2).
    /// Cada texto reproduce la lógica del SP original; las definiciones históricas están en la etiqueta git <c>sp-definiciones-archivo</c> (<c>Sql/Procedimientos/</c>).
    /// Las validaciones («existe», «NIT repetido»…) las hace el servicio con las consultas de este archivo dentro de
    /// una transacción. SQL compatible con SQL Server 2012.
    /// </summary>
    public static class ComandosBase
    {
        // ── Usuarios (antes SP_RegistrarUsuario, SP_EditarUsuario, sp_EliminarUsuario, sp_CambiarClaveUsuario, sp_GuardarImagenUsuario) ──
        public const string UsuarioExiste =
            "SELECT COUNT(*) FROM Usuarios WITH (UPDLOCK, HOLDLOCK) WHERE Correo = @Correo OR Usuario = @Usuario";

        public const string UsuarioInsertar =
            "INSERT INTO Usuarios (Usuario, Clave, Nombre, Apellidos, Correo, Telefono, [Admin], IdEmpresa) " +
            "VALUES (@Usuario, @Clave, @Nombre, @Apellidos, @Correo, @Telefono, @Admin, @IdEmpresa)";

        public const string UsuarioIdPorNombre = "SELECT Id FROM Usuarios WHERE Usuario = @Usuario";

        public const string UsuarioEditar =
            "UPDATE dbo.Usuarios SET Nombre = @Nombre, Apellidos = @Apellidos, Correo = @Correo, Telefono = @Telefono, " +
            "[Admin] = @Admin, IdEmpresa = @IdEmpresa, Usuario = @Usuario WHERE Id = @Id";

        public const string UsuarioEliminar = "DELETE FROM dbo.Usuarios WHERE Id = @Id";

        public const string UsuarioEliminarImagen = "DELETE FROM dbo.UsuarioImagenes WHERE UsuarioId = @Id";

        public const string UsuarioCambiarClave = "UPDATE Usuarios SET Clave = @NuevaClave WHERE Id = @IdUsuario";

        public const string UsuarioGuardarImagen =
            "IF EXISTS (SELECT 1 FROM UsuarioImagenes WHERE UsuarioId = @UsuarioId) " +
            "UPDATE UsuarioImagenes SET NombreImagen = @NombreImagen, TipoImagen = @TipoImagen, ImagenBase64 = @ImagenBase64, FechaCreacion = GETDATE() WHERE UsuarioId = @UsuarioId " +
            "ELSE " +
            "INSERT INTO UsuarioImagenes (UsuarioId, NombreImagen, TipoImagen, ImagenBase64) VALUES (@UsuarioId, @NombreImagen, @TipoImagen, @ImagenBase64)";

        // ── Empresas (antes sp_RegistrarEmpresa, sp_EditarEmpresa, sp_EliminarEmpresa) ──
        public const string EmpresaNitExiste = "SELECT COUNT(*) FROM Empresas WITH (UPDLOCK, HOLDLOCK) WHERE EmpNit = @EmpNit";

        public const string EmpresaInsertar =
            "INSERT INTO dbo.Empresas (EmpNombre, EmpNit, EmpDireccion, EmpTelefono, EmpCorreo, EmpAbreviatura) " +
            "VALUES (@EmpNombre, @EmpNit, @EmpDireccion, @EmpTelefono, @EmpCorreo, @EmpAbreviatura)";

        public const string EmpresaExiste = "SELECT COUNT(*) FROM Empresas WHERE EmpId = @EmpId";

        public const string EmpresaNitEnOtra = "SELECT COUNT(*) FROM Empresas WHERE EmpNit = @EmpNit AND EmpId <> @EmpId";

        public const string EmpresaActualizar =
            "UPDATE Empresas SET EmpNombre = @EmpNombre, EmpNit = @EmpNit, EmpDireccion = @EmpDireccion, EmpTelefono = @EmpTelefono, " +
            "EmpCorreo = @EmpCorreo, EmpAbreviatura = @EmpAbreviatura WHERE EmpId = @EmpId";

        // Mismo orden que el SP: empresa, reportes y auditoría de cargues de esa empresa.
        public const string EmpresaEliminar = "DELETE FROM Empresas WHERE EmpId = @EmpId";
        public const string EmpresaEliminarReportes = "DELETE FROM Reportes WHERE IdEmpresa = @EmpId";
        // Tablas con llave foránea hacia la empresa que NO se borran en cascada y la bloqueaban («conflicto con la restricción FOREIGN KEY»).
        // Son configuración propia de la empresa. Con IF OBJECT_ID por si el entorno no tiene alguna.
        public static readonly string[] EmpresaLimpiezaPrevia =
        {
            "IF OBJECT_ID('dbo.ConfigAnosHistoricos') IS NOT NULL DELETE FROM ConfigAnosHistoricos WHERE IdConfiguracion IN (SELECT Id FROM ConfiguracionesEmpresas WHERE IdEmpresa = @EmpId)",
            "IF OBJECT_ID('dbo.CargueHojasEmpresas') IS NOT NULL DELETE FROM CargueHojasEmpresas WHERE IdEmpresa = @EmpId",
            "IF OBJECT_ID('dbo.ConfiguracionIAEmpresa') IS NOT NULL DELETE FROM ConfiguracionIAEmpresa WHERE IdEmpresa = @EmpId",
            "IF OBJECT_ID('dbo.EmpresaPersonalizaciones') IS NOT NULL DELETE FROM EmpresaPersonalizaciones WHERE IdEmpresa = @EmpId",
            "IF OBJECT_ID('dbo.MenuOpcionesEmpresas') IS NOT NULL DELETE FROM MenuOpcionesEmpresas WHERE IdEmpresa = @EmpId",
            "IF OBJECT_ID('dbo.Rel_BalancePpto') IS NOT NULL DELETE FROM Rel_BalancePpto WHERE IdEmpresa = @EmpId",
        };

        // Una empresa con integraciones de API (claves, ejecuciones, idempotencia, webhooks) no se elimina: primero se retiran las integraciones.
        public const string EmpresaIntegraciones = "IF OBJECT_ID('dbo.Integraciones') IS NOT NULL SELECT COUNT(*) FROM Integraciones WHERE IdEmpresa = @EmpId ELSE SELECT 0";

        public const string EmpresaEliminarAuditoriaCargues = "DELETE FROM AuditoriaCargues WHERE IdEmpresa = @EmpId";

        // ── Reportes (antes sp_RegistrarReporte, sp_EditarReporte, sp_EliminarReporte) ──
        public const string ReporteEmpresaExiste = "SELECT COUNT(*) FROM dbo.Empresas WHERE EmpId = @IdEmpresa";

        public const string ReporteNombreExiste =
            "SELECT COUNT(*) FROM dbo.Reportes WITH (UPDLOCK, HOLDLOCK) WHERE IdEmpresa = @IdEmpresa AND Nombre = @Nombre";

        public const string ReporteInsertar =
            "INSERT INTO dbo.Reportes (IdEmpresa, Nombre, AñoInicial, AñoFinal, Descripcion, EnlaceHTML) " +
            "VALUES (@IdEmpresa, @Nombre, @AnioInicial, @AnioFinal, @Descripcion, @EnlaceHTML)";

        public const string ReporteExiste = "SELECT COUNT(*) FROM dbo.Reportes WHERE Id = @Id";

        public const string ReporteNombreEnOtro = "SELECT COUNT(*) FROM dbo.Reportes WHERE IdEmpresa = @IdEmpresa AND Nombre = @Nombre AND Id <> @Id";

        public const string ReporteActualizar =
            "UPDATE dbo.Reportes SET IdEmpresa = @IdEmpresa, Nombre = @Nombre, AñoInicial = @AnioInicial, AñoFinal = @AnioFinal, " +
            "Descripcion = @Descripcion, EnlaceHTML = @EnlaceHTML WHERE Id = @Id";

        public const string ReporteEliminar = "DELETE FROM dbo.Reportes WHERE Id = @Id";

        // ── Configuración por empresa (antes sp_GuardarConfiguracionBasica, sp_AgregarItemConfiguracion, sp_EliminarItemConfiguracion, sp_ActualizarOrdenConfiguracion) ──
        public const string ConfigIdPorEmpresa = "SELECT TOP 1 Id FROM ConfiguracionesEmpresas WHERE IdEmpresa = @IdEmpresa ORDER BY Id DESC";

        public const string ConfigInsertar =
            "INSERT INTO ConfiguracionesEmpresas (IdEmpresa, AnioEjecucion, SignoCreditos, Moneda, Unidad, FechaCreacion, UsuarioModificacion, FechaModificacion) " +
            "VALUES (@IdEmpresa, @AnioEjecucion, @SignoCreditos, @Moneda, @Unidad, GETDATE(), @UsuarioModificacion, GETDATE()); " +
            "SELECT CAST(SCOPE_IDENTITY() AS INT)";

        public const string ConfigActualizar =
            "UPDATE ConfiguracionesEmpresas SET AnioEjecucion = @AnioEjecucion, SignoCreditos = @SignoCreditos, Moneda = @Moneda, Unidad = @Unidad, " +
            "UsuarioModificacion = @UsuarioModificacion, FechaModificacion = GETDATE() WHERE Id = @Id";

        public const string ConfigCategoriasPorDefecto =
            "INSERT INTO ConfigCategorias (IdConfiguracion, NombreCategoria, Orden) VALUES " +
            "(@Id, 'ACTIVO CORRIENTE', 1), (@Id, 'ACTIVO NO CORRIENTE', 2), (@Id, 'PASIVO CORRIENTE', 3), (@Id, 'PASIVO NO CORRIENTE', 4)";

        public const string ConfigAjuste1PorDefecto =
            "INSERT INTO ConfigAjuste1 (IdConfiguracion, NombreAjuste, Orden) VALUES (@Id, 'Ebitda', 1), (@Id, 'No Ebitda', 2)";

        public const string ConfigAjuste2PorDefecto =
            "INSERT INTO ConfigAjuste2 (IdConfiguracion, NombreAjuste, Orden) VALUES (@Id, 'GASTOS FIJOS', 1), (@Id, 'VARIABLES', 2), (@Id, 'OTROS GASTOS', 3)";

        /// <summary>Listas de configuración: tipo → tabla, columna del nombre, mensajes y si admite reordenar. Los nombres de tabla/columna salen de aquí, nunca del usuario.</summary>
        public sealed class ListaConfig
        {
            public string Tabla, ColumnaNombre, MsgAgregado, MsgEliminado; public bool Ordenable;
            public string MaxOrden => "SELECT ISNULL(MAX(Orden),0) FROM " + Tabla + " WHERE IdConfiguracion = @IdConfiguracion";
            public string Insertar => "INSERT INTO " + Tabla + " (IdConfiguracion, " + ColumnaNombre + ", Orden) VALUES (@IdConfiguracion, @Valor, @Orden); SELECT CAST(SCOPE_IDENTITY() AS INT)";
            public string Eliminar => "DELETE FROM " + Tabla + " WHERE Id = @Id";
            public string ActualizarOrden => "UPDATE " + Tabla + " SET Orden = @Orden WHERE Id = @Id";
        }

        public static readonly System.Collections.Generic.Dictionary<string, ListaConfig> ListasConfig = new System.Collections.Generic.Dictionary<string, ListaConfig>
        {
            ["Empresa"] = new ListaConfig { Tabla = "ConfigEmpresasConsolidar", ColumnaNombre = "NombreEmpresa", MsgAgregado = "Empresa agregada exitosamente", MsgEliminado = "Empresa eliminada exitosamente", Ordenable = true },
            ["Pais"] = new ListaConfig { Tabla = "ConfigPaises", ColumnaNombre = "NombrePais", MsgAgregado = "País agregado exitosamente", MsgEliminado = "País eliminado exitosamente", Ordenable = true },
            ["Categoria"] = new ListaConfig { Tabla = "ConfigCategorias", ColumnaNombre = "NombreCategoria", MsgAgregado = "Categoría agregada exitosamente", MsgEliminado = "Categoría eliminada exitosamente", Ordenable = true },
            ["Tipo"] = new ListaConfig { Tabla = "ConfigTipos", ColumnaNombre = "NombreTipo", MsgAgregado = "Tipo agregado exitosamente", MsgEliminado = "Tipo eliminado exitosamente", Ordenable = true },
            ["LineaNegocio"] = new ListaConfig { Tabla = "ConfigLineasNegocio", ColumnaNombre = "NombreLinea", MsgAgregado = "Línea de negocio agregada exitosamente", MsgEliminado = "Línea de negocio eliminada exitosamente", Ordenable = true },
            ["Ajuste1"] = new ListaConfig { Tabla = "ConfigAjuste1", ColumnaNombre = "NombreAjuste", MsgAgregado = "Ajuste 1 agregado exitosamente", MsgEliminado = "Ajuste 1 eliminado exitosamente", Ordenable = true },
            ["Ajuste2"] = new ListaConfig { Tabla = "ConfigAjuste2", ColumnaNombre = "NombreAjuste", MsgAgregado = "Ajuste 2 agregado exitosamente", MsgEliminado = "Ajuste 2 eliminado exitosamente", Ordenable = true },
            // Solo agregar/eliminar: el SP de orden nunca lo incluyó.
            ["AnoHistorico"] = new ListaConfig { Tabla = "ConfigAnosHistoricos", ColumnaNombre = "NombreAno", MsgAgregado = "Año histórico agregado exitosamente", MsgEliminado = "Año histórico eliminado exitosamente", Ordenable = false },
        };

        // ── Supuestos del balance ppto (antes sp_InicializarSupuestosBalancePpto) ──
        public const string SupuestosYaTiene = "SELECT COUNT(*) FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @IdEmpresa";

        // Plantilla por defecto: BUFINS (IdEmpresa = 5); si no, la primera otra empresa que tenga filas.
        public const string SupuestosEmpresaReferencia =
            "SELECT CASE WHEN @IdEmpresa <> 5 AND EXISTS (SELECT 1 FROM dbo.Rel_BalancePpto WHERE IdEmpresa = 5) THEN 5 " +
            "ELSE (SELECT TOP 1 IdEmpresa FROM dbo.Rel_BalancePpto WHERE IdEmpresa <> @IdEmpresa ORDER BY IdEmpresa) END";

        public const string SupuestosColumnas =
            "SELECT STUFF((SELECT ', ' + QUOTENAME(c.COLUMN_NAME) FROM INFORMATION_SCHEMA.COLUMNS c " +
            "WHERE c.TABLE_NAME = 'Rel_BalancePpto' AND c.TABLE_SCHEMA = 'dbo' " +
            "AND c.COLUMN_NAME NOT IN ('IdEmpresa','IdUsuarioCarga','FechaCarga','IdUsuarioModificacion','FechaModificacion','Valor') " +
            "AND COLUMNPROPERTY(OBJECT_ID('dbo.Rel_BalancePpto'), c.COLUMN_NAME, 'IsIdentity') = 0 " +
            "AND COLUMNPROPERTY(OBJECT_ID('dbo.Rel_BalancePpto'), c.COLUMN_NAME, 'IsComputed') = 0 " +
            "ORDER BY c.ORDINAL_POSITION FOR XML PATH('')), 1, 2, '')";

        /// <summary>Copia la estructura de la empresa de referencia con Valor NULL. {0} = lista de columnas (ya con QUOTENAME, salida de <see cref="SupuestosColumnas"/>).</summary>
        public const string SupuestosInsertarPlantilla =
            "INSERT INTO dbo.Rel_BalancePpto ({0}, Valor, IdEmpresa, IdUsuarioCarga, FechaCarga) " +
            "SELECT {0}, NULL, @IdEmpresa, @IdUsuario, GETDATE() FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @Ref";

        // ── Copia de supuestos entre empresas (solo Super Admin) ──
        // Se cruza por (Id, Mes) y misma descripción; las filas CALCULO nunca se tocan.
        private const string SupuestosCruce =
            "FROM dbo.Rel_BalancePpto d INNER JOIN dbo.Rel_BalancePpto o ON o.Id = d.Id AND o.Mes = d.Mes " +
            "AND LTRIM(RTRIM(ISNULL(o.Descripcion,''))) = LTRIM(RTRIM(ISNULL(d.Descripcion,''))) " +
            "WHERE d.IdEmpresa = @Destino AND o.IdEmpresa = @Origen " +
            "AND UPPER(ISNULL(o.TipoUnidad,'')) <> 'CALCULO' AND UPPER(ISNULL(d.TipoUnidad,'')) <> 'CALCULO' ";

        public const string SupuestosCopiaConteo =
            "SELECT " +
            "(SELECT COUNT(*) FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @Origen AND UPPER(ISNULL(TipoUnidad,'')) <> 'CALCULO') AS FilasOrigen, " +
            "(SELECT COUNT(*) FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @Origen AND Valor IS NOT NULL AND UPPER(ISNULL(TipoUnidad,'')) <> 'CALCULO') AS ConValorOrigen, " +
            "(SELECT COUNT(*) FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @Destino AND UPPER(ISNULL(TipoUnidad,'')) <> 'CALCULO') AS FilasDestino, " +
            "(SELECT COUNT(*) FROM dbo.Rel_BalancePpto WHERE IdEmpresa = @Destino AND Valor IS NOT NULL AND UPPER(ISNULL(TipoUnidad,'')) <> 'CALCULO') AS ConValorDestino";

        /// <summary>Filas del destino que cambiarían: Nuevos = hoy vacías; Reemplazos = hoy con otro valor.</summary>
        public const string SupuestosCopiaImpacto =
            "SELECT SUM(CASE WHEN d.Valor IS NULL THEN 1 ELSE 0 END) AS Nuevos, " +
            "SUM(CASE WHEN d.Valor IS NOT NULL AND d.Valor <> o.Valor THEN 1 ELSE 0 END) AS Reemplazos, " +
            "SUM(CASE WHEN d.Valor IS NOT NULL AND d.Valor = o.Valor THEN 1 ELSE 0 END) AS Iguales " +
            SupuestosCruce + "AND o.Valor IS NOT NULL";

        /// <summary>{0} = asignación de auditoría opcional (vacía o «, d.IdUsuarioModificacion = @Usuario, d.FechaModificacion = GETDATE()»).</summary>
        public const string SupuestosCopiaAplicar =
            "UPDATE d SET d.Valor = o.Valor{0} " + SupuestosCruce +
            "AND o.Valor IS NOT NULL AND (d.Valor IS NULL OR (@Sobrescribir = 1 AND d.Valor <> o.Valor))";

        // ── Validación posterior al cargue de ejecución (antes SP_ValidarPlantillaInicial) ──
        // Revisa las tablas fijas Z_ del usuario/empresa si existen en el entorno (hoy ninguna existe, así que no genera errores).
        public const string ValidacionEmpresaDelUsuario = "SELECT IdEmpresa FROM dbo.Usuarios WHERE Id = @IdUsuario";

        public static readonly string[] ValidacionPlantilla =
        {
            "IF OBJECT_ID(N'dbo.Z_AñoEjecución') IS NOT NULL SELECT CONCAT('Z_AñoEjecución - Año inválido: \"', [AÑOACTUAL], '\". Debe ser el año actual (', YEAR(GETDATE()), ') sin puntos.') " +
            "FROM dbo.[Z_AñoEjecución] WHERE IdEmpresa = @IdEmpresa AND IdUsuario = @IdUsuario AND (TRY_CAST([AÑOACTUAL] AS INT) IS NULL OR [AÑOACTUAL] <> YEAR(GETDATE()))",

            "IF OBJECT_ID(N'dbo.Z_Empresas') IS NOT NULL SELECT CONCAT('Z_Empresas - Nombre de empresa inválido: \"', Z.EMPRESA, '\". No se encuentra en la lista de empresas registradas.') " +
            "FROM dbo.Z_Empresas Z LEFT JOIN dbo.Empresas E ON LTRIM(RTRIM(Z.EMPRESA)) = LTRIM(RTRIM(E.EmpNombre)) " +
            "WHERE Z.IdEmpresa = @IdEmpresa AND Z.IdUsuario = @IdUsuario AND E.EmpNombre IS NULL",

            "IF OBJECT_ID(N'dbo.Z_Ajuste1') IS NOT NULL SELECT CONCAT('Z_Ajuste1 - Valor inválido: \"', AJUSTE1, '\". Valores válidos: Ebitda, No Ebitda.') " +
            "FROM dbo.Z_Ajuste1 WHERE IdEmpresa = @IdEmpresa AND IdUsuario = @IdUsuario AND UPPER(LTRIM(RTRIM(AJUSTE1))) NOT IN ('EBITDA', 'NO EBITDA')",

            "IF OBJECT_ID(N'dbo.Z_Ajuste2') IS NOT NULL SELECT CONCAT('Z_Ajuste2 - Valor inválido: \"', AJUSTE2, '\". Valores válidos: GASTOS FIJOS, VARIABLES, OTROS GASTOS.') " +
            "FROM dbo.Z_Ajuste2 WHERE IdEmpresa = @IdEmpresa AND IdUsuario = @IdUsuario AND UPPER(LTRIM(RTRIM(AJUSTE2))) NOT IN ('GASTOS FIJOS', 'VARIABLES', 'OTROS GASTOS')",
        };
    }
}
