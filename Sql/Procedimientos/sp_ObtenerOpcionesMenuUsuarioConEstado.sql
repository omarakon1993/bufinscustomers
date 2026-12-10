 CREATE PROCEDURE [dbo].[sp_ObtenerOpcionesMenuUsuarioConEstado]
      @IdUsuario INT
  AS
  BEGIN
      SET NOCOUNT ON;

      SELECT m.Id, m.Codigo, m.Nombre, m.Descripcion, m.Icono, m.Orden,
             m.Controller, m.[Action], m.IdGrupo, m.SoloSuperAdmin, m.SoloAdminEmpresa,
             g.Nombre  AS NombreGrupo,
             g.Icono   AS IconoGrupo,
             c.Nombre  AS Categoria,
             c.Icono   AS IconoCategoria,
             c.Orden   AS OrdenCategoria,
             CASE WHEN p.IdMenuOpcion IS NOT NULL
                  THEN CAST(1 AS BIT)
                  ELSE CAST(0 AS BIT)
             END AS Asignado
      FROM   [dbo].[MenuOpciones]          m
      LEFT JOIN [dbo].[GruposMenu]          g ON m.IdGrupo    = g.Id
      LEFT JOIN [dbo].[CategoriasMenu]      c ON COALESCE(g.IdCategoria, m.IdCategoria) = c.Id
      LEFT JOIN [dbo].[UsuarioMenuPermisos] p ON m.Id         = p.IdMenuOpcion
                                             AND p.IdUsuario  = @IdUsuario
      WHERE  m.Activo = 1
      ORDER BY c.Orden, m.Orden;
  END;
GO
