CREATE PROCEDURE [dbo].[SP_RegistrarUsuario] (
@Usuario VARCHAR(200),
@Clave VARCHAR(200),
@Nombre VARCHAR(200),
@Apellidos VARCHAR(200),
@Correo VARCHAR(200),
@Telefono VARCHAR(200),
@Admin VARCHAR(200),
@IdEmpresa VARCHAR(200),
@Registrado BIT OUTPUT,
@Mensaje VARCHAR(100) OUTPUT)
AS
BEGIN
	SET @Correo=LTRIM(RTRIM(@Correo))

	IF(NOT EXISTS(SELECT * FROM Usuarios WHERE Correo = @Correo OR Usuario = @Usuario))
	BEGIN
		INSERT INTO Usuarios (Usuario, Clave, Nombre, Apellidos, Correo, Telefono, [Admin], IdEmpresa) VALUES (@Usuario, @Clave, @Nombre, @Apellidos, @Correo, @Telefono, @Admin, @IdEmpresa)
		SET @Registrado=1
		SET @Mensaje='Usuario registrado'
	END
	ELSE
	BEGIN
		SET @Registrado=0
		SET @Mensaje='Usuario o correo ya existente'
	END

END
GO
