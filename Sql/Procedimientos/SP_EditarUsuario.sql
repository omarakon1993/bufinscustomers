CREATE PROCEDURE [dbo].[SP_EditarUsuario]
    @Id INT,
    @Nombre VARCHAR(50),
	@Apellidos VARCHAR(100),
    @Correo VARCHAR(200),
    @Telefono VARCHAR(15),
	@Admin TINYINT,
	@IdEmpresa INT,
	@Usuario VARCHAR(50)
AS
BEGIN
    UPDATE dbo.usuarios
    SET Nombre = @Nombre,
		Apellidos = @Apellidos,
        Correo = @Correo,
        Telefono = @Telefono,
		[Admin] =@Admin,
		IdEmpresa = @IdEmpresa,
		Usuario = @Usuario
    WHERE Id = @Id;
END;
GO
