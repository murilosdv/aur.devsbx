using Aurore.Foundation.AspNetCore.MinimalApis;
using Aurore.Foundation.AspNetCore.MinimalApis.Configuration;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace __ROOT__.App.Api.Configuration;

internal static class ResourcesConfiguration
{
    internal static WebApplication MapAppResources(this WebApplication app, MinimalEndpointCatalog endpoints)
    {
        app.MapStandardMinimalEndpoints(endpoints, api => api
            .ProducesProblem(StatusCodes.Status503ServiceUnavailable));

        return app;
    }
}
