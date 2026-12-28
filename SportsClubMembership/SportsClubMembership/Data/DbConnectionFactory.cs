using Npgsql;

namespace SportsClubMembership.Data
{
    public class DbConnectionFactory
    {
        public const string VariableEntorno = "SPORTSCLUB_DB";

        private readonly string _connectionString;

        public DbConnectionFactory()
        {
            _connectionString = Environment.GetEnvironmentVariable(VariableEntorno)
                ?? throw new InvalidOperationException(
                    $"Falta la variable de entorno {VariableEntorno} con la cadena de conexión a PostgreSQL. Consulta el README.");
        }

        public NpgsqlConnection GetConnection()
        {
            return new NpgsqlConnection(_connectionString);
        }
    }
}
