  -- 3. Actualizar sp_AgregarItemConfiguracion → agregar caso AnoHistorico
  CREATE PROCEDURE [dbo].[sp_AgregarItemConfiguracion]
      @Tipo NVARCHAR(50), @IdConfiguracion INT, @Valor NVARCHAR(200),
      @Resultado BIT OUTPUT, @Mensaje NVARCHAR(255) OUTPUT, @IdInsertado INT OUTPUT
  AS
  BEGIN
      SET NOCOUNT ON;
      BEGIN TRY
          DECLARE @MaxOrden INT
          IF @Tipo = 'Empresa'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigEmpresasConsolidar WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigEmpresasConsolidar (IdConfiguracion,NombreEmpresa,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Empresa agregada exitosamente'
          END
          ELSE IF @Tipo = 'Pais'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigPaises WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigPaises (IdConfiguracion,NombrePais,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='País agregado exitosamente'
          END
          ELSE IF @Tipo = 'Categoria'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigCategorias WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigCategorias (IdConfiguracion,NombreCategoria,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Categoría agregada exitosamente'
          END
          ELSE IF @Tipo = 'Tipo'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigTipos WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigTipos (IdConfiguracion,NombreTipo,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Tipo agregado exitosamente'
          END
          ELSE IF @Tipo = 'LineaNegocio'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigLineasNegocio WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigLineasNegocio (IdConfiguracion,NombreLinea,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Línea de negocio agregada exitosamente'
          END
          ELSE IF @Tipo = 'Ajuste1'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigAjuste1 WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigAjuste1 (IdConfiguracion,NombreAjuste,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Ajuste 1 agregado exitosamente'
          END
          ELSE IF @Tipo = 'Ajuste2'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigAjuste2 WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigAjuste2 (IdConfiguracion,NombreAjuste,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Ajuste 2 agregado exitosamente'
          END
          ELSE IF @Tipo = 'AnoHistorico'
          BEGIN
              SELECT @MaxOrden = ISNULL(MAX(Orden),0) FROM ConfigAnosHistoricos WHERE IdConfiguracion=@IdConfiguracion
              INSERT INTO ConfigAnosHistoricos (IdConfiguracion,NombreAno,Orden) VALUES (@IdConfiguracion,@Valor,@MaxOrden+1)
              SET @IdInsertado=SCOPE_IDENTITY(); SET @Resultado=1; SET @Mensaje='Año histórico agregado exitosamente'
          END
          ELSE
          BEGIN SET @Resultado=0; SET @Mensaje='Tipo de configuración no válido' END
      END TRY
      BEGIN CATCH
          SET @Resultado=0; SET @Mensaje='Error: '+ERROR_MESSAGE()
      END CATCH
  END
GO
