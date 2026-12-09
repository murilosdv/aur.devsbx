using System;
using System.Threading.Tasks;
using __ROOT__.Features;
using __ROOT__.Features.Configuration;
using __ROOT__.Infra.Configuration;
using __ROOT__.Infra.Contexts;
using Aurore.Foundation.AspNetCore.Configuration;
using Aurore.Foundation.Core.Features;
using Aurore.Foundation.Core.Pagination.Models;
using Aurore.Foundation.Core.Results;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Time.Testing;

namespace __ROOT__.Tests.Integration.Support;

public sealed class FeaturesFixture : IAsyncLifetime
{
    private TestDatabase? _database;

    public FakeTimeProvider Time { get; } = new(new DateTimeOffset(2026, 11, 11, 10, 0, 0, TimeSpan.Zero));

    public ServiceProvider Provider { get; private set; } = null!;

    public async ValueTask InitializeAsync()
    {
        _database = await TestDatabase.CreateAsync(TestContext.Current.CancellationToken);

        Provider = new ServiceCollection()
            .AddLogging()
            .AddSingleton<TimeProvider>(Time)
            .AddSingleton(new PaginationOptions { DefaultPageSize = 10, MaxPageSize = 50 })
            .AddStandardValidators([typeof(IFeatures).Assembly])
            .AddAppFeatures()
            .AddAppDatabase(_database.Options)
            .BuildServiceProvider();
    }

    public async ValueTask DisposeAsync()
    {
        await Provider.DisposeAsync();

        if (_database is not null)
            await _database.DisposeAsync();
    }

    public async Task<Result<TResponse>> RunAsync<TFeature, TRequest, TResponse>(TRequest request)
        where TFeature : Feature<TRequest, TResponse>
        where TRequest : notnull
    {
        await using var scope = Provider.CreateAsyncScope();

        return await scope.ServiceProvider.GetRequiredService<TFeature>().HandleAsync(request, TestContext.Current.CancellationToken);
    }

    public async Task<Result> RunAsync<TFeature, TRequest>(TRequest request)
        where TFeature : Feature<TRequest>
        where TRequest : notnull
    {
        await using var scope = Provider.CreateAsyncScope();

        return await scope.ServiceProvider.GetRequiredService<TFeature>().HandleAsync(request, TestContext.Current.CancellationToken);
    }

    public async Task<T> QueryAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = Provider.CreateAsyncScope();

        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }
}
