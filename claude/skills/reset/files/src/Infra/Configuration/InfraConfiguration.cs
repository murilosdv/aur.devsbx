using __ROOT__.Core.Settings;
using __ROOT__.Infra.Contexts;
using Aurore.Foundation.EntityFrameworkCore.Postgres.Configuration;
using Aurore.Foundation.EntityFrameworkCore.Postgres.HealthChecks;
using Aurore.Foundation.EntityFrameworkCore.Postgres.Models;
using Microsoft.Extensions.DependencyInjection;

namespace __ROOT__.Infra.Configuration;

public static class InfraConfiguration
{
    public static IServiceCollection AddAppInfra(this IServiceCollection services, AppSettings appSettings)
    {
        return services
            .AddAppDatabase(appSettings.Postgres)
            .AddPostgresHealthCheck(appSettings.Postgres);
    }

    public static IServiceCollection AddAppDatabase(this IServiceCollection services, PostgresOptions postgres)
    {
        return services.AddStandardDbContext<AppDbContext>(postgres);
    }
}
