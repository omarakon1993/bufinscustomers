  -- 2. Actualizar sp_ObtenerConfiguracionPorEmpresa → agregar Resultado 9
  CREATE PROCEDURE [dbo].[sp_ObtenerConfiguracionPorEmpresa]
      @IdEmpresa INT
  AS
  BEGIN
      SET NOCOUNT ON;
      DECLARE @IdConfiguracion INT
      SELECT @IdConfiguracion = Id FROM ConfiguracionesEmpresas WHERE IdEmpresa = @IdEmpresa

      -- Resultado 1: Configuración principal
      SELECT c.Id, c.IdEmpresa, c.AnioEjecucion, c.SignoCreditos, c.Moneda, c.Unidad,
             c.FechaCreacion, c.FechaModificacion, c.UsuarioModificacion, e.EmpNombre AS NombreEmpresa
      FROM ConfiguracionesEmpresas c
      LEFT JOIN Empresas e ON c.IdEmpresa = e.EmpId
      WHERE c.IdEmpresa = @IdEmpresa

      IF @IdConfiguracion IS NULL RETURN

      -- Resultado 2: Empresas a consolidar
      SELECT Id, IdConfiguracion, NombreEmpresa, Orden FROM ConfigEmpresasConsolidar WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 3: Países
      SELECT Id, IdConfiguracion, NombrePais, Orden FROM ConfigPaises WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 4: Categorías
      SELECT Id, IdConfiguracion, NombreCategoria, Orden FROM ConfigCategorias WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 5: Tipos
      SELECT Id, IdConfiguracion, NombreTipo, Orden FROM ConfigTipos WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 6: Líneas de negocio
      SELECT Id, IdConfiguracion, NombreLinea, Orden FROM ConfigLineasNegocio WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 7: Ajuste 1
      SELECT Id, IdConfiguracion, NombreAjuste, Orden FROM ConfigAjuste1 WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 8: Ajuste 2
      SELECT Id, IdConfiguracion, NombreAjuste, Orden FROM ConfigAjuste2 WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
      -- Resultado 9: Años históricos
      SELECT Id, IdConfiguracion, NombreAno, Orden FROM ConfigAnosHistoricos WHERE IdConfiguracion = @IdConfiguracion ORDER BY Orden
  END
GO
