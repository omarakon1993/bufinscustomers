  CREATE PROCEDURE [dbo].[sp_EditarEmpresa]
      @EmpId        INT,                                                                                                                                                                                                         @EmpNombre    NVARCHAR(100),
      @EmpNit       VARCHAR(20),
      @EmpDireccion VARCHAR(200),
      @EmpTelefono  VARCHAR(20)  = NULL,
      @EmpCorreo    VARCHAR(150) = NULL,
      @EmpAbreviatura VARCHAR(12) = NULL,
      @Actualizado  BIT           OUTPUT,
      @Mensaje      VARCHAR(200) OUTPUT
  AS
  BEGIN
      SET @Actualizado = 0;
      SET @Mensaje = '';

      BEGIN TRY
          IF NOT EXISTS (SELECT 1 FROM Empresas WHERE EmpId = @EmpId)
          BEGIN
              SET @Mensaje = 'La empresa no existe.';
              RETURN;
          END

          IF EXISTS (SELECT 1 FROM Empresas WHERE EmpNit = @EmpNit AND EmpId <> @EmpId)
          BEGIN
              SET @Mensaje = 'El NIT ya está registrado en otra empresa.';
              RETURN;
          END

          UPDATE Empresas
          SET EmpNombre    = @EmpNombre,
              EmpNit       = @EmpNit,
              EmpDireccion = @EmpDireccion,
              EmpTelefono  = @EmpTelefono,
              EmpCorreo    = @EmpCorreo,
              EmpAbreviatura = @EmpAbreviatura
          WHERE EmpId = @EmpId;

          SET @Actualizado = 1;
          SET @Mensaje = 'Empresa actualizada correctamente.';
      END TRY
      BEGIN CATCH
          SET @Actualizado = 0;
          SET @Mensaje = ERROR_MESSAGE();
      END CATCH
  END;
GO
