---
name: add-http-dependency
description: Adds a call to another HTTP service in a service built from aur.archetypes.api. Creates the settings in every environment, the registration with resilience and authentication (anonymous, API key, static bearer token, OAuth2 client credentials, or a custom handler), and a typed client with its interface. Use when the service must call an upstream API.
argument-hint: <Name> <auth: none|api-key|bearer|client-credentials|custom> [base URL per environment]
---

# Add an HTTP dependency

Declared once in settings and registered once in code. The client gets the base address, the default headers, the correlation id, the standard resilience pipeline, telemetry and, when asked, authentication. The foundation guide is `docs/aspnetcore/http-dependencies.md` in aur.foundation.

## Ask only what is missing

- **Name:** PascalCase, the settings key and the client name (`Billing`).
- **Base URL** for Development (a local or devsbx address), Staging and Production.
- **Authentication:** none, API key header, static bearer token, OAuth2 client credentials (token URL, client id, scopes), or a custom handler (signing).
- **Readiness:** whether it is part of readiness (`HealthCheck`), and whether it is `Critical`. Critical makes this service answer 503 when the dependency is down.
- **Calls:** what the service calls on it. That decides the typed client's methods. Without an answer, register a named client only.

## Files

The root namespace is `RootNamespace` in `src/Core/Core.csproj`, without `.Core`.

### 1. Name: `src/Core/Constants/HttpDependencyNames.cs`

Create it if it is missing; one constant per dependency.

```csharp
namespace <Root>.Core.Constants;

public static class HttpDependencyNames
{
    public const string Billing = "Billing";
}
```

### 2. Settings, in all four `appsettings*.json` files

**`appsettings.json`:** what is the same everywhere. A secret, or a value that differs by environment, is left empty.

```json
"HttpDependencies": {
  "Billing": {
    "BaseUrl": "",
    "RequestHeaders": { "Accept": "application/json" },
    "PropagateCorrelationId": true,
    "ClientCredentials": { "TokenUrl": "", "ClientId": "<name>-api", "ClientSecret": "", "Scopes": ["billing.read"] },
    "HealthCheck": { "ReadinessEndpoint": "/health/ready", "TimeoutSeconds": 5, "Critical": false, "Tags": [] }
  }
}
```

**The environment files:**

- **`appsettings.Development.json`:** the local values. A devsbx Keycloak token URL is `http://127.0.0.1:8080/realms/aurorelabs/protocol/openid-connect/token`, and a devsbx secret is `local-dev-secret`.
- **`appsettings.Staging.json` and `appsettings.Production.json`:**
  - The real URLs.
  - Every secret as `{{NAME}}`: the environment variable that supplies it, for example `{{BILLING_CLIENT_SECRET}}` for `HttpDependencies__Billing__ClientCredentials__ClientSecret`.
  - Never a real secret in a file.
- **`docker-compose.yaml`:** when a Development value is `127.0.0.1` but the container must reach a devsbx service by name, add a variable (`HttpDependencies__Billing__ClientCredentials__TokenUrl: http://sbx-keycloak:8080/...`).

**Which sections:**

- **API key:** an `ApiKey` section (`HeaderName`, `Value`).
- **Client credentials:** a `ClientCredentials` section.
- **Static bearer token:** no section. The token comes from its own setting, through `/aur:add-setting`, or an environment variable.
- **Third-party APIs:** `PropagateCorrelationId: false`, so they do not see internal ids.

The `HttpDependencies` dictionary is validated at startup by `AppSettingsValidator`, which is already wired: absolute URLs, no local address in production, non-empty secrets.

### 3. Client, when there are calls to make

**Interface:** `src/Core/Clients/<Name>/I<Name>Client.cs`, with the records it returns next to it in the same folder.

```csharp
public interface IBillingClient
{
    public Task<Invoice?> GetInvoiceAsync(string number, CancellationToken cancellationToken);
}
```

**Implementation:** `src/Infra/Clients/<Name>/<Name>Client.cs`, `internal sealed`, taking the configured `HttpClient`.

- **Path parameters:** escape them (`Uri.EscapeDataString`).
- **404:** a missing resource is `null`, not an exception.
- **Other failures:** `EnsureSuccessStatusCode()`, and let resilience and the exception handler deal with it.
- **Naming policy:** if the upstream does not use camel case, give a `JsonSerializerOptions` for it.

```csharp
internal sealed class BillingClient(HttpClient http) : IBillingClient
{
    public async Task<Invoice?> GetInvoiceAsync(string number, CancellationToken cancellationToken)
    {
        using var response = await http.GetAsync($"invoices/{Uri.EscapeDataString(number)}", cancellationToken);

        if (response.StatusCode is HttpStatusCode.NotFound)
            return null;

        response.EnsureSuccessStatusCode();

        return await response.Content.ReadFromJsonAsync<Invoice>(cancellationToken);
    }
}
```

### 4. Registration: `src/Infra/Configuration/InfraConfiguration.cs`

Add a private `AddAppHttpDependencies(this IServiceCollection services, AppSettings appSettings)` if it is missing, and call it last in `AddAppInfra`. Add one block per dependency:

```csharp
var billing = appSettings.HttpDependencies.GetRequired(HttpDependencyNames.Billing);

// Typed (with a client); untyped: AddStandardHttpDependency(HttpDependencyNames.Billing, billing)
services
    .AddStandardHttpDependency<IBillingClient, BillingClient>(HttpDependencyNames.Billing, billing)
    .AddStandardClientCredentials(billing.ClientCredentials);
```

| Authentication | Chain |
|---|---|
| None | nothing |
| API key | `.AddStandardApiKey(billing.ApiKey)` |
| Static bearer token | `.AddStandardBearerToken(appSettings.<Section>.<Token>)` (with or without the `Bearer ` prefix) |
| Client credentials | `.AddStandardClientCredentials(billing.ClientCredentials)` |
| Custom | `services.AddTransient<BillingSigningHandler>();` then `.AddHttpMessageHandler<BillingSigningHandler>()`. The handler lives in `src/Infra/Clients/<Name>`. |

The usings are `Aurore.Foundation.AspNetCore.HttpDependencies.Configuration`, plus the constants, the client and its interface.

### 5. Test of the client: `tests/Tests/Infra/Clients/<Name>/<Name>ClientTests.cs`

A unit test with `tests/Tests/Support/StubHttpHandler.cs` (no network). Copy it from `${CLAUDE_PLUGIN_ROOT}/skills/add-tests/files` if the service does not have it yet. Build the client on `new HttpClient(handler) { BaseAddress = new Uri("https://billing.test/") }` and test what is ours:

- The answer is read into the records.
- Parameters are escaped in the address.
- 404 is `null`.
- A failure throws.

## Verify

1. `dotnet build <solution>` and `dotnet format <solution> --verify-no-changes`.
2. Tests: `make test`, or `make wsl-test` on Windows. `AppSettingsFileTests` loads the real files strictly, so a typo in a key or a local URL in Production fails there.
3. Report:
   - The settings keys per environment.
   - The environment variables a deployment must supply (the `{{…}}` placeholders).
   - Whether readiness now depends on it.
