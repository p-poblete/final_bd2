# SportsClubMembership

Aplicación de escritorio (C# Windows Forms y PostgreSQL) para que un club deportivo gestione socios, membresías, pagos y control de acceso. Proyecto final de Base de Datos II.

## Funciones principales

- Registrar socios, con foto opcional, junto con su primera membresía (queda como `Pendiente`).
- Listar y editar socios.
- Renovar membresías (mensual, trimestral, semestral o anual).
- Registrar el pago de membresías pendientes, lo que las activa.
- Procesar accesos: se permite solo con la membresía `Activo` y sin vencer; cada intento queda registrado.

En la base de datos:

- Funciones PL/pgSQL para registrar, renovar, pagar y procesar accesos.
- Trigger que, al crear o cambiar la fecha de fin de una membresía, guarda alertas de vencimiento en la tabla `alertas` (no se envían).
- Índices sobre membresías y pagos.

## Tecnologías

C#, .NET 8 (`net8.0-windows`), Windows Forms, PostgreSQL y Npgsql 10.0.0.

## Requisitos e instalación

Requisitos:

- Windows.
- [SDK de .NET 8](https://dotnet.microsoft.com/download/dotnet/8.0) o superior, con el runtime de escritorio de .NET 8. Como alternativa, Visual Studio 2022 con la carga de trabajo "Desarrollo de escritorio de .NET".
- PostgreSQL en `localhost:5432`, con `psql` disponible en el `PATH`.

1. Clonar el repositorio:

   ```powershell
   git clone https://github.com/p-poblete/final_bd2.git
   cd final_bd2
   ```

2. Crear las tablas, funciones y trigger (PowerShell):

   ```powershell
   $env:PGCLIENTENCODING = "UTF8"
   psql -U postgres -d postgres -f SportsClub.sql
   ```

   La aplicación usa la base `postgres`, así que las tablas deben crearse ahí. El script también crea una base `SportsClub` que la aplicación no utiliza.

   Ejecútalo con `psql`, sobre una base sin estas tablas. No uses la herramienta de consultas de pgAdmin para lanzar el archivo completo, porque `CREATE DATABASE` no puede ejecutarse dentro de una transacción.

   El script se ejecuta sin errores y deja un socio de ejemplo con sus membresías y un pago. Si creaste la base con una versión anterior del script, ejecuta antes `DROP FUNCTION pagar_membresia(INT, NUMERIC, VARCHAR);` y vuelve a crear la función `pagar_membresia`.

3. Configurar la conexión. La aplicación la lee de la variable de entorno `SPORTSCLUB_DB` y muestra un error si falta. En PowerShell (ajusta los valores a tu servidor):

   ```powershell
   $env:SPORTSCLUB_DB = "Host=localhost;Port=5432;Username=postgres;Password=TU_CONTRASEÑA;Database=postgres"
   ```

   Así vale solo para esa ventana. Para dejarla guardada en tu usuario (necesario si abres la solución con Visual Studio; reinícialo después):

   ```powershell
   [Environment]::SetEnvironmentVariable("SPORTSCLUB_DB", $env:SPORTSCLUB_DB, "User")
   ```

4. Compilar y ejecutar:

   ```powershell
   dotnet run --project SportsClubMembership/SportsClubMembership
   ```

   En Visual Studio: abrir `SportsClubMembership/SportsClubMembership.sln` y pulsar F5.

## Tests

No hay tests automatizados. El flujo de [GitHub Actions](.github/workflows/build.yml) solo compila la solución.

## Estructura

```text
SportsClub.sql              Esquema, funciones, trigger y consultas
SportsClubMembership/
  SportsClubMembership.sln
  SportsClubMembership/
    Data/                   Conexión a PostgreSQL
    Models/                 Entidades
    Services/               Consultas y llamadas a las funciones
    Forms/                  Pantallas
    Utils/                  Estilos de la interfaz
```

## Estado y limitaciones

Proyecto académico.

- No hay un proceso programado que suspenda o marque las membresías vencidas; el acceso se deniega al comparar la fecha de fin.
- Las fotos se guardan en la carpeta `Fotos` junto al ejecutable.

## Autoría y licencia

Piero Fabricio Poblete Andía, Universidad La Salle Arequipa.

Licencia [MIT](LICENSE).
