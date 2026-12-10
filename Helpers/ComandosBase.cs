namespace bufinscustomers.Helpers
{
    /// <summary>
    /// Sentencias de escritura que antes vivían en procedimientos almacenados (migración de SP a código, fase 2).
    /// Cada texto reproduce la lógica del SP original; las definiciones históricas están en <c>Sql/Procedimientos/</c>.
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
    }
}
