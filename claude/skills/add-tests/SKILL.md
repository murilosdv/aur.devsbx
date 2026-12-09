---
name: add-tests
description: Sweeps a service built from aur.archetypes.api for code without tests and writes the missing ones. Covers request validators (unit), features on a real PostgreSQL, endpoints over HTTP with real Keycloak tokens, HTTP clients and settings validators. Skips stubs that still throw NotImplementedException. Use after implementing logic, or to catch up on tests.
argument-hint: [Area or path to limit the sweep]
---

# Add the missing tests

Read `docs/instructions/testing.md` of the service first; its rules win over this file.

**Test our logic, never the framework or a package:** a test that would still pass with our code deleted is not worth writing. Every test should fail for a real bug.

## 1. Find what has no test

With an argument, limit the sweep to that area or path. Pair each source file with the test file the table expects:

| Source | Test | Kind |
|---|---|---|
| `src/App.Api/Resources/<Area>/Endpoints/<X>Endpoint.cs`, the `<X>BodyValidator` | `tests/Tests/App.Api/Resources/<Area>/<X>BodyValidatorTests.cs` | Unit |
| `src/Features/<Area>/<Feature>.cs` | `tests/Tests.Integration/Features/<Area>/<Feature>Tests.cs` | PostgreSQL |
| The endpoints of `src/App.Api/Resources/<Area>` | `tests/Tests.Integration/App.Api/<Area>/<Area>EndpointsTests.cs` | HTTP and tokens |
| `src/Infra/Clients/<Name>/<Name>Client.cs` | `tests/Tests/Infra/Clients/<Name>/<Name>ClientTests.cs` | Unit, `StubHttpHandler` |
| `src/Core/Validators/<X>OptionsValidator.cs` | `tests/Tests/Core/Validators/<X>OptionsValidatorTests.cs` | Unit |
| `src/Core/Domain/*` with behavior (a value object, a factory) | `tests/Tests/Core/Domain/<X>Tests.cs` | Unit |
| An endpoint or feature whose test file exists | Read the test file: is every rule and every error of the source exercised? | |

**Skip** features whose `ExecuteAsync` still throws `NotImplementedException`, and the HTTP tests of their endpoints. Their validator tests can still be written. List them in the report as waiting for logic.

Before writing anything, show the list (what will be written, what is skipped). Then write it.

## 2. Bring in the support the tests need

A reset service has no test support. `files/` (next to this file) has it, at the paths it goes to in the repository. Copy a file only when a test you are writing uses it, and only if it is not there yet. Replace `__ROOT__` with the root namespace, and `__DB_PREFIX__` with the service's short name and an underscore (`orders_`). Copy each file together with the first test that uses it: a fixture nobody uses is a warning, and `dotnet format --verify-no-changes` fails on it.

| File | Needed by |
|---|---|
| `tests/Tests.Integration/Support/TestDatabase.cs` | Every test with a database: a fresh database per test class, created from the model and dropped afterwards. |
| `tests/Tests.Integration/Support/FeaturesFixture.cs` | Feature tests: `RunAsync`, `QueryAsync`, a `FakeTimeProvider`. Register what the features need (options, stubs) in it. |
| `tests/Tests.Integration/Support/ApiFixture.cs` | Endpoint tests: the real application on a test database, real devsbx tokens, `SendAsync`, `SendWithApiKeyAsync` and `JsonAsync`, and the collection `ApiCollection`. Needs the two below. |
| `tests/Tests.Integration/Support/KeycloakTokens.cs`, `Ipv4Handler.cs` | `ApiFixture`: client credential tokens from the devsbx Keycloak, over IPv4. |
| `tests/Tests/Support/StubHttpHandler.cs` | HTTP client unit tests. |

`tests/Tests.Integration/PlaceholderTests.cs`, left by the reset, is deleted as soon as the first real integration test exists.

## 3. How each kind is written

### Common rules

- Folders mirror the source; namespaces follow folders.
- `[Trait("Feature", "<what>")]` on the class, so `--filter-trait "Feature=…"` runs it.
- `DisplayName` reads as a rule: "A reader cannot write an order".
- Explicit `// Arrange`, `// Act`, `// Assert`; `// Arrange & Act` when they merge, or an empty `// Arrange` when there is nothing to arrange.
- Sets of cases are `TheoryData` with `MemberData`, not long `InlineData` lists.
- A helper used by one file stays in it.
- Use `TestContext.Current.CancellationToken`.

### Request validator (unit)

Follow the archetype's `CreatePostBodyValidatorTests`:

- Empty and too long fail, naming the fields.
- Exactly at the limits passes.
- Use the limits from `<Area>Rules` (`new string('x', OrderRules.ReferenceMaxLength + 1)`), never literal numbers.

```csharp
[Trait("Feature", "Order input")]
public sealed class CreateOrderBodyValidatorTests
{
    private readonly CreateOrderBodyValidator _validator = new();

    [Fact(DisplayName = "The reference is required, with a limit on its length")]
    public void ReferenceIsRequiredAndLimited() { … }
}
```

### Feature (PostgreSQL)

`IClassFixture<FeaturesFixture>`. Each class gets its own database, created from the model.

- **Running a feature:**
  - With a response: `features.RunAsync<TFeature, TRequest, TResponse>(request)`.
  - Without one: `features.RunAsync<TFeature, TRequest>(request)`.
- **Checking the database:** `features.QueryAsync(db => …)`.
- **Time:** `features.Time` (a `FakeTimeProvider`) controls the clock.
- **Cases:** one per rule (the success and its effect in the database), and one per error the feature or its `FeatureValidator` returns.
  - Assert the error's `Code` and `Kind` from `AppErrors`, never the message.
  - Make the data unique per test (`Guid.NewGuid()`), because the database is shared by the class.
- **Builders:** a helper that builds data several test classes need (create an order) goes into `FeaturesFixture` as a method.
- **New services:** if the feature takes a service the fixture lacks (a client, an options record), register a stub or test value in `FeaturesFixture`.

### Endpoints (HTTP, real tokens)

`[Collection(ApiCollection.Name)]` with `ApiFixture`: the real application, its database, and real devsbx Keycloak tokens.

- **Calling it:** `api.SendAsync(user, method, path, body?, idempotencyKey?)`.
  - `user` is `"alice"`, `"carol"` or `"dave"` (readers), `"bob"` (admin and editor), or `null` (anonymous).
  - `api.SendWithApiKeyAsync` calls as the API key client `local-tester` (reader, `api.read`).
  - `ApiFixture.JsonAsync(response)` reads the body.
- **What to test** is what the endpoint owns, not the feature's rules (the feature tests have those):
  - Who may call it: anonymous is 401; a caller without the role or scope is 403; an allowed one succeeds. Only for requirements the endpoint actually declares.
  - The status codes and the `Location` of a creation.
  - That an invalid body is a 400 naming the fields.
  - The shape of the answer (camel case names, enums as text).
  - Idempotent replay, when `.WithIdempotency()` is on.
- **Data:** create what the test needs through the API itself, made unique per test.

### HTTP client (unit)

`new HttpClient(new StubHttpHandler(status, json)) { BaseAddress = new Uri("https://<name>.test/") }`. Test:

- Reading the upstream's document, including its naming policy.
- Escaping of parameters (`handler.Request!.RequestUri`).
- 404 becomes `null`.
- A failure throws.

### Settings validator (unit)

- One case per rule.
- Production refuses what development accepts.
- Build the options in the test; no files.

## 4. Run and report

1. `dotnet format <solution> --verify-no-changes`.
2. Tests: `make test`, or `make wsl-test` on Windows. Both start the devsbx and print the coverage summary.
3. **A test that fails because the code is wrong:** do not bend the test. Report it with the failing case, as a bug.
4. Report:
   - The tests added, per file.
   - What was skipped, waiting for logic.
   - Bugs found.
   - The coverage line from the summary.
