---
name: add-endpoint
description: Scaffolds one endpoint of a service built from aur.archetypes.api, with no business logic. Creates the feature (request, response, a handler that throws NotImplementedException), the endpoint (route, body record, request validator), the resource group when the area is new, and the Bruno request. Use when adding an endpoint or a use case.
argument-hint: <Area> <METHOD> <Name> [route] [fields], e.g. Orders POST CreateOrder
---

# Add an endpoint

The **shape** only: route, request, response, input validation, wiring. The business logic, authorization, entities and tests are not written here. They are left for the user and for `/aur:add-entity`, `/aur:add-error` and `/aur:add-tests`.

## Names

- **Root namespace:** read it from `RootNamespace` in `src/Core/Core.csproj`, without `.Core` (for example `Aurore.Orders.Api`).
- **Solution:** the `*.slnx` at the root.
- **Area:** plural PascalCase (`Orders`). Its URL is the area in slug case (`/v1/orders`), from `<Area>Resource`.
- **Feature:** a verb and a noun (`CreateOrder`, `GetOrder`, `SearchOrders`, `UpdateOrder`, `DeleteOrder`).
- **Types:**
  - The feature's input is `<Feature>Request`.
  - The output is `<Resource>Response` (`OrderResponse`); the items of a page are `<Resource>SummaryResponse`.
  - The body bound from JSON is `<Feature>Body`, with `<Feature>BodyValidator`.
  - A query filter is `<Feature>Filter`, wrapped in the request.
  - The endpoint is `<Feature>Endpoint`.

## Ask only what you cannot infer

Ask once, together, only what is missing:

- **Fields:** route parameters, body or query fields, and response fields, with types. Without them, ask. An empty record is fine only if the user says so.
- **Caller:** whether the request needs the caller (the subject from the token). Only then add `ClaimsPrincipal user` and `user.ToCaller()`.

**Never add on your own:** `RequireRoles`, `RequireScopes`, `WithIdempotency`, rate limiting, caching, `AllowAnonymous`. Authorization is decided per endpoint by the user. Every group requires an authenticated caller by default, so a new endpoint is closed until then.

## Files

### 1. Feature: `src/Features/<Area>/<Feature>.cs`

The request, and the response when only this feature uses it, live in this file. A response used by two features goes to `src/Features/<Area>/Shared/<Resource>Response.cs`; move it there when the second feature appears. The handler throws. It takes no constructor dependencies yet, because an unread parameter is a warning.

```csharp
using System;
using System.Threading;
using System.Threading.Tasks;
using Aurore.Foundation.Core.Features;
using Aurore.Foundation.Core.Results;

namespace <Root>.Features.<Area>;

public sealed record CreateOrderRequest(string Reference, decimal Total);

public sealed record OrderResponse(Guid Id, string Reference, decimal Total, DateTimeOffset CreatedAt);

public sealed class CreateOrder : Feature<CreateOrderRequest, OrderResponse>
{
    protected override ValueTask<Result<OrderResponse>> ExecuteAsync(
        CreateOrderRequest request,
        CancellationToken cancellationToken)
    {
        throw new NotImplementedException();
    }
}
```

**Variants:**

- **No answer body** (delete, an action that answers 204): `Feature<TRequest>`, with `ValueTask<Result> ExecuteAsync`.
- **A numbered page:** a filter class `SearchOrdersFilter : TimestampPageRequest` (from `Aurore.Foundation.Core.Pagination.Models`) with the optional filter properties, in the same file. The request is `SearchOrdersRequest(SearchOrdersFilter Filter)`, plus the caller if needed. The response is `Page<OrderSummaryResponse>`.
- **A cursor page:** `TimestampCursorRequest` and `CursorPage<T>`. See the foundation's pagination guide.

### 2. Resource: `src/App.Api/Resources/<Area>/<Area>Resource.cs`

Only if it does not exist:

```csharp
using Aurore.Foundation.AspNetCore.MinimalApis;

namespace <Root>.App.Api.Resources.<Area>;

internal sealed class OrdersResource : ResourceGroup;
```

### 3. Endpoint: `src/App.Api/Resources/<Area>/Endpoints/<Feature>Endpoint.cs`

One endpoint per file. The body record and its validator live in the same file, and the `<param>` XML docs on the body record are shown on the Scalar page. The validator checks the **shape** only: required fields (`NotEmpty`), the lengths and ranges the user gave, and formats. A rule that reads the database or knows the domain does not belong here; it is a `FeatureValidator` next to the feature, written with the logic.

```csharp
using System.Threading;
using System.Threading.Tasks;
using <Root>.Features.<Area>;
using Aurore.Foundation.AspNetCore.Extensions;
using Aurore.Foundation.AspNetCore.MinimalApis;
using Aurore.Foundation.Core.Validation;
using FluentValidation;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.AspNetCore.Routing;

namespace <Root>.App.Api.Resources.<Area>.Endpoints;

/// <param name="Reference">The reference of the order.</param>
/// <param name="Total">The total of the order.</param>
internal sealed record CreateOrderBody(string Reference, decimal Total);

internal sealed class CreateOrderBodyValidator : RequestValidator<CreateOrderBody>
{
    public CreateOrderBodyValidator()
    {
        RuleFor(x => x.Reference).NotEmpty();
    }
}

internal sealed class CreateOrderEndpoint : MinimalEndpoint<OrdersResource>
{
    public override RouteHandlerBuilder Map(IEndpointRouteBuilder builder)
    {
        return builder.MapPost(string.Empty, Handle);

        static async Task<Results<Created<OrderResponse>, ProblemHttpResult>> Handle(
            CreateOrderBody body,
            CreateOrder feature,
            CancellationToken cancellationToken)
        {
            var result = await feature.HandleAsync(new CreateOrderRequest(body.Reference, body.Total), cancellationToken);

            return result.ToHttpResult(order => TypedResults.Created($"/v1/orders/{order.Id}", order));
        }
    }
}
```

| Kind | Map | Handler parameters | Return type | Return |
|---|---|---|---|---|
| Create | `MapPost(string.Empty, …)` | body | `Results<Created<R>, ProblemHttpResult>` | `result.ToHttpResult(x => TypedResults.Created($"/v1/<area>/{x.Id}", x))`, or `Ok<R>` when the response has no identifier |
| Get one | `MapGet("{id:guid}", …)` | `Guid id` | `Results<Ok<R>, ProblemHttpResult>` | `result.ToHttpResult()` |
| List | `MapGet(string.Empty, …)` plus `.ProducesPage<R>()` | `[AsParameters] <Feature>Filter filter` | `Results<Ok<Page<R>>, ProblemHttpResult>` | `result.ToHttpResult()` |
| Replace or change | `MapPut` / `MapPatch("{id:guid}", …)` | `Guid id` and body | `Results<Ok<R>, ProblemHttpResult>` | `result.ToHttpResult()` |
| Delete, or an action without a body | `MapDelete("{id:guid}", …)` / `MapPost("{id:guid}/<action>", …)` | `Guid id` | `Results<NoContent, ProblemHttpResult>` | `result.ToHttpResult()` |

- **Lists** need `using Aurore.Foundation.AspNetCore.Pagination.Extensions;` and `using Aurore.Foundation.Core.Pagination.Models;`.
- **The caller**, when asked for: `ClaimsPrincipal user` and `user.ToCaller()`, with `using System.Security.Claims;` and `using <Root>.App.Api.Resources.Shared;`.
- **No business decision in the endpoint:** it maps HTTP to the request and the `Result` to HTTP.
- **Usings:** keep only the ones used. The format check fails on extra ones.

### 4. Bruno: `bruno/<Area>/`

- **A new area folder** gets `folder.yml`:

```yaml
info:
  name: <Area>
  type: folder
  seq: <next free seq among the root folders>

request: {}
```

- **One request per endpoint**, named in kebab case (`create.yml`, `get.yml`, `delete.yml`), with its `seq`. Follow `bruno/Auth/login-bob.yml` and the existing requests:
  - `url` is `"{{host}}/v1/<area>…"`.
  - `auth` is `type: bearer` and `token: "{{bob}}"`.
  - A JSON body carries the fields.
  - One assertion on the status the endpoint is meant to answer (`201`, `200`, `204`).
  - The request fails until the logic exists, which is honest.
  - Save ids from the answer (`bru.setVar`) when a later request of the folder needs them.
- **The table in `bruno/README.md`** gets a row for a new folder.

## Verify

1. `dotnet build <solution>` with no warnings, and `dotnet format <solution> --verify-no-changes`.
2. Run the integration tests, which start the application and check the endpoint catalog (repeated names, versions):
   - `make test` on Linux or macOS.
   - `make wsl-test` on Windows.
3. Report:
   - The files created.
   - The route, for example `POST /v1/orders`.
   - What is left: the logic in `ExecuteAsync`; authorization (`RequireRoles`, `RequireScopes`), idempotency for creations (`.WithIdempotency()`); the tests (`/aur:add-tests`).
