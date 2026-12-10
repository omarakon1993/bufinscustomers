  -- 4. Actualizar sp_EliminarItemConfiguracion → agregar caso AnoHistorico
  CREATE PROCEDURE [dbo].[sp_EliminarItemConfiguracion]
      @Tipo NVARCHAR(50), @Id INT,
      @Resultado BIT OUTPUT, @Mensaje NVARCHAR(255) OUTPUT
  AS
  BEGIN
      SET NOCOUNT ON;
      BEGIN TRY
          IF @Tipo='Empresa'       BEGIN DELETE FROM ConfigEmpresasConsolidar WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Empresa eliminada exitosamente' END
          ELSE IF @Tipo='Pais'     BEGIN DELETE FROM ConfigPaises WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='País eliminado exitosamente' END
          ELSE IF @Tipo='Categoria' BEGIN DELETE FROM ConfigCategorias WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Categoría eliminada exitosamente' END
          ELSE IF @Tipo='Tipo'     BEGIN DELETE FROM ConfigTipos WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Tipo eliminado exitosamente' END
          ELSE IF @Tipo='LineaNegocio' BEGIN DELETE FROM ConfigLineasNegocio WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Línea de negocio eliminada exitosamente' END
          ELSE IF @Tipo='Ajuste1'  BEGIN DELETE FROM ConfigAjuste1 WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Ajuste 1 eliminado exitosamente' END
          ELSE IF @Tipo='Ajuste2'  BEGIN DELETE FROM ConfigAjuste2 WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Ajuste 2 eliminado exitosamente' END
          ELSE IF @Tipo='AnoHistorico' BEGIN DELETE FROM ConfigAnosHistoricos WHERE Id=@Id; SET @Resultado=1; SET @Mensaje='Año histórico eliminado exitosamente' END
          ELSE BEGIN SET @Resultado=0; SET @Mensaje='Tipo de configuración no válido' END
      END TRY
      BEGIN CATCH
          SET @Resultado=0; SET @Mensaje='Error: '+ERROR_MESSAGE()
      END CATCH
  END
GO
