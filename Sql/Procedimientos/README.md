# Procedimientos almacenados de `bufinscustomers`

Copia de las definiciones **tal como estaban en la BD el 2026-12-09** (extraídas de `sys.sql_modules`, solo lectura). Antes solo vivían en la base de datos (la carpeta `Sql/` se había vaciado). Cada `.sql` es la definición completa para recrear el SP.

> **Estos archivos son referencia y respaldo, no migraciones.** No se ejecutan solos: los scripts de `Sql/` son manuales y no se asume que corrieron en cada entorno.

## Plan de migración a código (servicios + `Helpers/Bd.cs`)

- **Se quedan:** los 8 `sp_Modelo*` y, por la regla de paridad Excel↔API, `sp_ValidarCargueStaging` y `sp_ConfirmarCargueStaging` (únicos SP de reglas de cargue).
- **Fase 0 (esta):** respaldo de definiciones, este mapa, prueba guardián de inventario y retiro del SP sin uso.
- **Fase 5 (preparada 2026-12-09):** los 27 SP migrados ya están renombrados `zz_` en producción; `Retirar_Fase5_Eliminar_Todo.sql` los elimina de una vez tras observar. Quedan solo `sp_Modelo*` y los 2 de staging (más `zz_sp_ValidarCargueStaging_Backup`). La prueba `ElCodigoSoloLlamaALosSpPermitidos` impide volver a llamar otros.
- **Fase 4 (HECHA 2026-12-09):** `SP_ValidarPlantillaInicial` → `CargueOrquestadorService.EjecutarValidacionDatos`. Verificado contra la BD: mismo resultado que el SP (éxito y «empresa no determinada»); las 4 tablas Z_ que revisa no existen hoy, por lo que no genera errores.
- **Fase 3 (HECHA 2026-12-09):** configuración por empresa y supuestos del balance ppto en servicios (`Bd.Tx.Sobre` permite reutilizar la transacción del cierre de año).
- **Fase 2 (HECHA 2026-12-09):** escrituras de empresas, usuarios y reportes en servicios con transacción (`Bd.EnTransaccion`, `Helpers/ComandosBase.cs`); la ruta pública `Acceso/Registrar` (sin vista, con SP mal llamado) se retiró.
- **Fase 1 (HECHA 2026-12-09):** lecturas (`sp_Obtener*`), verificadas contra la BD comparando el resultado completo del SP y de la consulta nueva (14 casos idénticos). Los SP quedan en la BD hasta la fase 5. **Fase 2:** altas, ediciones y bajas de empresas, usuarios y reportes. **Fase 3:** configuración por empresa. **Fase 4:** `SP_ValidarPlantillaInicial` (verificar si sigue vivo).
- **Fase 5 (retiro):** por cada SP migrado: renombrar a `zz_<nombre>`, observar unos días en producción y recién entonces `DROP`.
- Al migrar: conservar **todas** las validaciones y mensajes del SP (ver la columna «Notas» y leer la definición), la transacción donde la había y los errores de negocio con su texto.

| SP | Fase | Líneas | Parámetros | Lo llama | Notas |
|---|---|---|---|---|---|
| `sp_ActualizarOrdenConfiguracion` | 3 ✔ migrado 2026-12-09 | 119 | @Tipo, @IdsOrdenados, @Resultado OUT, @Mensaje OUT | ConfiguracionEmpresaService.cs | temporales, OUTPUT |
| `sp_AgregarItemConfiguracion` | 3 ✔ migrado 2026-12-09 | 66 | @Tipo, @IdConfiguracion, @Valor, @Resultado OUT, @Mensaje OUT, @IdInsertado OUT | ConfiguracionEmpresaController.cs, ConfiguracionEmpresaService.cs | OUTPUT |
| `sp_CambiarClaveUsuario` | 2 ✔ migrado 2026-12-09 | 9 | @IdUsuario, @NuevaClave | UsuarioController.cs | — |
| `sp_ConfirmarCargueStaging` | Se queda (cargues) | 93 | @IdLote, @IdHistorialGenerado | CargueStagingService.cs | cursor, SQL dinámico |
| `sp_EditarEmpresa` | 2 ✔ migrado 2026-12-09 | 44 | @EmpId, @EmpNombre, @EmpNit, @EmpDireccion, @EmpTelefono, @EmpCorreo, @EmpAbreviatura, @Actualizado OUT, @Mensaje OUT | EmpresaService.cs | OUTPUT, 2 validación(es) IF EXISTS |
| `sp_EditarReporte` | 2 ✔ migrado 2026-12-09 | 51 | @Id, @IdEmpresa, @Nombre, @AñoInicial, @AñoFinal, @Descripcion, @EnlaceHTML | ReportesService.cs | 4 error(es) lanzado(s), 3 validación(es) IF EXISTS |
| `SP_EditarUsuario` | 2 ✔ migrado 2026-12-09 | 24 | @Id, @Nombre, @Apellidos, @Correo, @Telefono, @Admin, @IdEmpresa, @Usuario | UsuarioController.cs | — |
| `sp_EliminarEmpresa` | 2 ✔ migrado 2026-12-09 | 12 | @EmpId | EmpresaService.cs | — |
| `sp_EliminarItemConfiguracion` | 3 ✔ migrado 2026-12-09 | 24 | @Tipo, @Id, @Resultado OUT, @Mensaje OUT | ConfiguracionEmpresaService.cs | OUTPUT |
| `sp_EliminarReporte` | 2 ✔ migrado 2026-12-09 | 23 | @Id | ReportesService.cs | 2 error(es) lanzado(s), 1 validación(es) IF EXISTS |
| `sp_EliminarUsuario` | 2 ✔ migrado 2026-12-09 | 20 | @Id | UsuarioController.cs | 1 validación(es) IF EXISTS |
| `sp_GuardarConfiguracionBasica` | 3 ✔ migrado 2026-12-09 | 100 | @IdEmpresa, @AnioEjecucion, @SignoCreditos, @Moneda, @Unidad, @UsuarioModificacion, @Resultado OUT, @Mensaje OUT | ConfiguracionEmpresaController.cs, ConfiguracionEmpresaService.cs | OUTPUT |
| `sp_GuardarImagenUsuario` | 2 ✔ migrado 2026-12-09 | 24 | @UsuarioId, @NombreImagen, @TipoImagen, @ImagenBase64 | UsuarioController.cs | 1 validación(es) IF EXISTS |
| `sp_InicializarSupuestosBalancePpto` | 3 ✔ migrado 2026-12-09 | 36 | @IdEmpresa, @IdUsuario, @Filas OUT | SupuestosBalancePptoService.cs | SQL dinámico, OUTPUT, 1 validación(es) IF EXISTS |
| `sp_ModeloBalance` | Se queda (Modelo) | 249 | @IdEmpresa, @IdUsuario, @Masivo, @Externo, @IdEscenario | InformeBalanceService.cs, BalanceGeneralModels.cs | temporales, cursor, SQL dinámico, OUTPUT, 2 validación(es) IF EXISTS |
| `sp_ModeloBalanceDiff` | Se queda (Modelo) | 295 | @IdEmpresa, @IdUsuario, @Masivo, @Externo, @IncluirTesoreria, @IdEscenario | — | temporales, SQL dinámico, OUTPUT, 1 validación(es) IF EXISTS |
| `sp_ModeloBalancePpto` | Se queda (Modelo) | 570 | @IdEmpresa, @IdUsuario, @Masivo, @Externo, @IncluirTesoreria, @IdEscenario | — | temporales, cursor, SQL dinámico, OUTPUT, 4 validación(es) IF EXISTS |
| `sp_ModeloFlujoCaja` | Se queda (Modelo) | 362 | @IdEmpresa, @IdUsuario, @Masivo, @IdEscenario | — | temporales, cursor, 1 validación(es) IF EXISTS |
| `sp_ModeloFlujoEfectivo` | Se queda (Modelo) | 293 | @IdEmpresa, @IdUsuario, @Masivo, @IdEscenario | — | temporales, cursor, 1 validación(es) IF EXISTS |
| `sp_ModeloLineasNegocio` | Se queda (Modelo) | 129 | @IdEmpresa, @IdUsuario, @Masivo, @IdEscenario | — | temporales, 3 validación(es) IF EXISTS |
| `sp_ModeloPYG` | Se queda (Modelo) | 555 | @IdEmpresa, @IdUsuario, @Masivo, @Externo, @IdEscenario | InformePYGService.cs, EstadoResultadosPYGModels.cs | temporales, cursor, SQL dinámico, OUTPUT, 2 validación(es) IF EXISTS |
| `sp_ModeloTesoreriaPpto` | Se queda (Modelo) | 497 | @IdEmpresa, @IdUsuario, @Masivo, @Externo, @IdEscenario | InformeTesoreriaPptoService.cs, InformeTesoreriaPptoModels.cs | temporales, cursor, 2 validación(es) IF EXISTS |
| `sp_ObtenerAlertasHome` | 1 ✔ migrado 2026-12-09 | 100 | @IdsEmpresas | sin llamadores (reglas en `AlertasHomeService` (hoy sin reglas, igual que el SP)) | temporales |
| `sp_ObtenerAuditoriaCarguesPorEmpresa` | 1 ✔ migrado 2026-12-09 | 20 | @IdEmpresa | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerCodigosPermisosUsuario` | 1 ✔ migrado 2026-12-09 | 15 | @IdUsuario | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerConfiguracionPorEmpresa` | 1 ✔ migrado 2026-12-09 | 37 | @IdEmpresa | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerEmpresas` | 1 ✔ migrado 2026-12-09 | 11 | — | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerMenuUsuario` | 1 ✔ migrado 2026-12-09 | 49 | @IdUsuario, @NivelAdmin | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerModelosEjecucion` | 1 ✔ migrado 2026-12-09 | 18 | — | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerOpcionesMenuUsuarioConEstado` | 1 ✔ migrado 2026-12-09 | 25 | @IdUsuario | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerReportes` | 1 ✔ migrado 2026-12-09 | 22 | — | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | — |
| `sp_ObtenerUsuarios` | 1 ✔ migrado 2026-12-09 | 26 | — | sin llamadores (consulta en `Helpers/ConsultasBase.cs`) | temporales |
| `sp_RegistrarEmpresa` | 2 ✔ migrado 2026-12-09 | 36 | @EmpNombre, @EmpNit, @EmpDireccion, @EmpTelefono, @EmpCorreo, @EmpAbreviatura, @Registrado OUT, @Mensaje OUT | EmpresaService.cs | OUTPUT, 1 validación(es) IF EXISTS |
| `sp_RegistrarReporte` | 2 ✔ migrado 2026-12-09 | 45 | @IdEmpresa, @Nombre, @AñoInicial, @AñoFinal, @Descripcion, @EnlaceHTML, @Registrado OUT, @Mensaje OUT | ReportesService.cs | OUTPUT, 2 validación(es) IF EXISTS |
| `SP_RegistrarUsuario` | 2 ✔ migrado 2026-12-09 | 28 | @Usuario, @Clave, @Nombre, @Apellidos, @Correo, @Telefono, @Admin, @IdEmpresa, @Registrado OUT, @Mensaje OUT | AccesoController.cs, UsuarioController.cs | OUTPUT |
| `sp_ValidarCargueStaging` | Se queda (cargues) | 449 | @IdLote | DatosController.Cargue.cs, HomeController.cs, AlertasHomeService.cs, CargueOrquestadorService.Api.cs, CargueOrquestadorService.cs, CargueStagingService.cs, ApiV1.cs, CargueHojasModels.cs, CargueLoteModels.cs | transacción, SQL dinámico, OUTPUT, 5 validación(es) IF EXISTS |
| `sp_ValidarCargueStaging_Backup` | 0 (sin uso: retirar) | 632 | @IdLote | — | transacción, SQL dinámico, OUTPUT, 7 validación(es) IF EXISTS |
| `SP_ValidarPlantillaInicial` | 4 ✔ migrado 2026-12-09 | 94 | @IdUsuario | CargueOrquestadorService.cs, CargueExcelModels.cs | temporales, 1 validación(es) IF EXISTS |

`sp_ValidarCargueStaging_Backup` no lo usa ningún código; su retiro está preparado en `Retirar_sp_ValidarCargueStaging_Backup.sql` (manual, **no se ejecutó**).
