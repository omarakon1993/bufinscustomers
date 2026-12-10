  CREATE PROCEDURE [dbo].[sp_ObtenerMenuUsuario]
      @IdUsuario  INT,
      @NivelAdmin TINYINT
  AS
  BEGIN
      SET NOCOUNT ON;

      IF @NivelAdmin = 2
      BEGIN
          -- Super Admin: todas las opciones activas
          SELECT m.Id, m.Codigo, m.Nombre, m.NombreEN, m.Descripcion, m.Icono, m.Orden,
                 m.Controller, m.[Action], m.IdGrupo, m.IdCategoria,
                 m.SoloSuperAdmin, m.SoloAdminEmpresa, m.EsDestacado,
                 g.Nombre   AS NombreGrupo,
                 g.NombreEN AS NombreGrupoEN,
                 g.Icono    AS IconoGrupo,
                 c.Nombre   AS Categoria,
                 c.NombreEN AS NombreCategoriaEN,
                 c.Icono    AS IconoCategoria,
                 c.Orden    AS OrdenCategoria
          FROM   [dbo].[MenuOpciones]  m
          LEFT JOIN [dbo].[GruposMenu]     g ON m.IdGrupo    = g.Id
          LEFT JOIN [dbo].[CategoriasMenu] c ON COALESCE(g.IdCategoria, m.IdCategoria) = c.Id
          WHERE  m.Activo = 1
          ORDER BY c.Orden, m.Orden;
      END
      ELSE
      BEGIN
          -- Usuario normal / Admin empresa: solo opciones asignadas
          SELECT m.Id, m.Codigo, m.Nombre, m.NombreEN, m.Descripcion, m.Icono, m.Orden,
                 m.Controller, m.[Action], m.IdGrupo, m.IdCategoria,
                 m.SoloSuperAdmin, m.SoloAdminEmpresa, m.EsDestacado,
                 g.Nombre   AS NombreGrupo,
                 g.NombreEN AS NombreGrupoEN,
                 g.Icono    AS IconoGrupo,
                 c.Nombre   AS Categoria,
                 c.NombreEN AS NombreCategoriaEN,
                 c.Icono    AS IconoCategoria,
                 c.Orden    AS OrdenCategoria
          FROM   [dbo].[MenuOpciones]  m
          LEFT JOIN [dbo].[GruposMenu]     g ON m.IdGrupo    = g.Id
          LEFT JOIN [dbo].[CategoriasMenu] c ON COALESCE(g.IdCategoria, m.IdCategoria) = c.Id
          JOIN  [dbo].[UsuarioMenuPermisos] p ON m.Id = p.IdMenuOpcion
                                             AND p.IdUsuario = @IdUsuario
          WHERE  m.Activo = 1
          ORDER BY c.Orden, m.Orden;
      END
  END;
GO
