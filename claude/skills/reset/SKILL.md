---
name: reset
description: Turns a fresh copy of aur.archetypes.api into an empty new service. Removes the blog, the playground, the email service, the HTTP dependency examples and the migrations, then renames the solution, namespaces, database, containers and docs. Use once, right after copying the archetype, before adding anything of your own.
argument-hint: <ServiceName in PascalCase, e.g. Orders>
---

# Reset the archetype into a new service

This leaves a service that **builds and passes its tests** with no domain at all: the host, the settings, authentication, the database wiring and the Bruno sign-in. Everything else in the archetype is a showcase and goes. The archetype repository stays the reference for how things are done.

`files/` (next to this file) holds the exact contents of the files the reset rewrites. Copy each one to the same path in the repository, replacing `__ROOT__` with the old root namespace (`Aurore.Archetypes.Api`). The rename in step 4 then moves everything to the new names at once.

## 0. Check before touching anything

1. The working directory is a copy of the archetype: `Archetypes.Api.slnx` and `src/App.Api/Playground` exist. If neither does, the reset was already done: stop and say so.
2. `git status` is clean, so the reset can be undone. If it is not clean, stop and ask.
3. Settle the names. From the argument (`Orders`), derive them and show them to the user before going on:

| What | Rule | `Orders` gives |
|---|---|---|
| Solution, assembly | `<Name>.Api` | `Orders.Api.slnx`, `Orders.Api.dll` |
| Root namespace | `Aurore.<Name>.Api` | `Aurore.Orders.Api` |
| Kebab name: database, image, Sonar | `<name>-api` | `orders-api`, `aur/orders-api`, `aur.orders.api` |
| Container and compose service | `aur-<name>-api` | `aur-orders-api` |
| Compose network | `<name>` | `orders` |
| Test database prefix | `<name>_` | `orders_` |
| `AppInformation:Component` | `<Name>API` | `OrdersAPI` |

`AppInformation` also needs `Domain`, `Boundary` and `Description`. Ask the user for them if they did not give them. Keep `Maintainer` unless the user names another team.

## 1. Delete

```
src/App.Api/Playground
src/App.Api/Resources/Authors  src/App.Api/Resources/Comments  src/App.Api/Resources/Feed  src/App.Api/Resources/Posts
src/Core/Clients  src/Core/Domain/Entities  src/Core/Domain/PostSlug.cs
src/Core/Constants/BlogRules.cs  src/Core/Constants/HttpDependencyNames.cs
src/Core/Settings/EmailOptions.cs  src/Core/Validators/EmailOptionsValidator.cs
src/Features/Authors  src/Features/Comments  src/Features/Posts  src/Features/Shared
src/Infra/Clients  src/Infra/Contexts/Configurations
tools/Tools.Migrations/History
tests/Tests/App.Api/Resources/Authors  tests/Tests/App.Api/Resources/Comments  tests/Tests/App.Api/Resources/Posts
tests/Tests/Core/Clients  tests/Tests/Core/Domain  tests/Tests/Core/Validators  tests/Tests/Infra
tests/Tests.Integration/App.Api/Authentication  tests/Tests.Integration/App.Api/Blog  tests/Tests.Integration/App.Api/OpenApi
tests/Tests.Integration/Features  tests/Tests.Integration/Support  tests/Tests/Support
bruno/Blog  bruno/Playground
docs/guides/blog.md  docs/guides/playground.md  docs/guides/using-as-a-template.md
```

Use `git rm -r -q`.

- **Migrations:** delete them. Do not generate a new one: there is no model yet. The first `make db-reset` after the first entity creates `InitialDb`.
- **Test support:** all of it goes: fixtures, `TestDatabase`, the Keycloak helpers and `StubHttpHandler`. What a service needs depends on what it has, so `/aur:add-tests` copies them in with the first test that uses them.
- **Kept on purpose:** `Caller` and `CallerExtensions` (the subject from the token), `AppScopes`, the settings and their tests, `TestEnvironment`, `bruno/Auth`, `bruno/environments`, `tools/Tools.Migrations` without `History`.

## 2. Rewrite

**Copy from `files/`, replacing `__ROOT__`:**

| File | What it is now |
|---|---|
| `src/Core/Constants/AppPatterns.cs` | No patterns. |
| `src/Core/Errors/AppErrors.cs` | No errors. |
| `src/App.Api/Configuration/ResourcesConfiguration.cs` | Without the layering filter. |
| `src/Infra/Configuration/InfraConfiguration.cs` | The database and its health check only. No `AddUniqueViolationErrors` (the decorator works without a map; `/aur:add-entity` adds it with the first unique index). No HTTP dependencies (`/aur:add-http-dependency` adds them). |
| `src/Infra/Contexts/AppDbContext.cs` | No `DbSet`s. |
| `tests/Tests.Integration/PlaceholderTests.cs` | One `Assert.True(true)`. A test project with no tests fails the run; the file is deleted with the first real integration test. |

**Edit in place:**

- `src/Core/Settings/AppSettings.cs`: remove the `Email` property.
- `src/Core/Validators/AppSettingsValidator.cs`: remove the `Email` rule.
- The four `src/App.Api/appsettings*.json` files: remove `Email` and `HttpDependencies` entirely. Remove the `RequestPipeline:OutputCache:Policies:short` policy and the `RequestPipeline:RateLimiting:Policies:tests` policy. Keep `standard` and `long-running`, and the `ApiKeys` client `local-tester` (the devsbx uses it).
- `docker-compose.yaml`: remove the `Email__Host` variable. Left in, the container fails validation at start.
- `Makefile`: remove the Playground from `REPORT_CLASS_FILTERS` (keep the generated code filters) and from `SONAR_COVERAGE_EXCLUSIONS`:
  - `REPORT_CLASS_FILTERS := -Program;-Microsoft.AspNetCore.OpenApi.Generated*;-System.Runtime.CompilerServices*;-System.Text.RegularExpressions.Generated*`
  - `SONAR_COVERAGE_EXCLUSIONS := src/App.Api/Program.cs`

## 3. Build before renaming

```
dotnet build Archetypes.Api.slnx
dotnet format Archetypes.Api.slnx --verify-no-changes
```

Fix anything here, while the names are still the archetype's.

## 4. Rename

1. `git mv Archetypes.Api.slnx <Name>.Api.slnx`.
2. Replace in every tracked file (`git grep -l` then edit), **longest first**:

| From | To |
|---|---|
| `Aurore.Archetypes.Api` | `Aurore.<Name>.Api` |
| `Archetypes.Api` | `<Name>.Api` |
| `aur.archetypes.api` | `aur.<name>.api` |
| `aur-archetypes-api` | `aur-<name>-api` |
| `aur/archetypes-api` | `aur/<name>-api` |
| `archetypes-api` | `<name>-api` |
| `archetypes_` | `<name>_` |
| `ArchetypesAPI` | `<Name>API` |

3. By hand:
   - `AppInformation` in `appsettings.json` (`Domain`, `Boundary`, `Description`).
   - The compose network `archetypes`, in both places.
   - `bruno/opencollection.yml` `info.name` becomes `<Name> API`.
4. `git grep -n -i archetype` must now find only intended mentions: "started from the API archetype" in the README and changelog.

## 5. Docs

The rules stay; the examples that no longer exist go. When a rule needs an example, write it with placeholders (`<Area>`, `<Feature>`) instead of inventing a domain.

- `README.md`:
  - Title `Aurore | <Name> @ API`, and a first paragraph from `AppInformation:Description`, saying the service was started from the API archetype.
  - "What you get" keeps the platform bullets (layers, authentication, settings, database, container, tests) and loses the blog and playground ones.
  - The tree loses "the blog story, the playground examples".
  - The guides table loses the blog, playground and template rows.
  - "Run it" and "Test it" stay.
- `docs/guides/*.md` and `docs/instructions/*.md`:
  - Remove sentences and links that point at `blog.md`, `playground.md` or `using-as-a-template.md`.
  - Remove the blog-specific examples (`BlogRules`, posts, authors, the email service).
  - Remove the `Email` row of the settings table and Mailpit as a requirement.
  - `testing.md`: no Playground in the coverage section. `Support/` is described as what the first tests bring (the fixtures, `TestDatabase`), not as something that exists. Remove `RecordingEmailSender`.
- `bruno/README.md`: the table has `Auth` only; the requirements are PostgreSQL and Keycloak.
- `CHANGELOG.md`: keep the header and the link to the instructions, then start over:

```markdown
## [Unreleased]

### Added

- The service, started from the API archetype: the host, typed and validated settings, Keycloak tokens and API keys, PostgreSQL, telemetry, health checks, a container, and the test fixtures for PostgreSQL and Keycloak.
```

Check that no link is broken: `grep -rn -E '\]\([^)]*(blog|playground|using-as-a-template)\.md' .` finds nothing.

## 6. Verify

1. `dotnet build <Name>.Api.slnx` with no warnings, and `dotnet format <Name>.Api.slnx --verify-no-changes`.
2. Tests:
   - `make test` on Linux or macOS.
   - On Windows, `make wsl-test`: Smart App Control blocks the test binaries.
   - Expect **8 tests, 0 failed**: 7 unit (settings files, caller) and the integration placeholder.
3. Leftovers. Review every hit; some are legitimate words in the docs:

```
git grep -n -i -E '\b(blog|posts?|comments?|authors?|playground|e-?mail|mailpit|moderat\w*|github|randomuser|inventory|slug)\b' -- . ':!CHANGELOG.md'
```

4. Report:
   - The names chosen.
   - What was deleted, by group.
   - The test result.
   - That the first entity is followed by `make db-reset` to create `InitialDb`.

Do not commit unless the user asks.
