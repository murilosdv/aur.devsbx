---
name: check
description: Checks a service built from aur.archetypes.api before a commit or a release. Runs the build, format and tests, then reviews conventions, layering, Bruno coverage, settings, endpoints still stubbed or without authorization, the changelog and leftovers of the archetype. Reports findings and fixes only what the user approves. Use before committing, opening a PR or releasing.
argument-hint: [--fix]
---

# Check the service

This skill reports; it does not change code unless the user approves the fixes, or passed `--fix` for the mechanical ones. Do the steps in order, and keep going after a failure, so the report is complete.

## 1. Build, format, tests

- **Build:** `dotnet build <solution>`. Errors, and every warning (the archetype builds without warnings).
- **Format:** `dotnet format <solution> --verify-no-changes`. With `--fix`, run `dotnet format <solution>` and say which files changed.
- **Tests:** `make test`, or `make wsl-test` on Windows (Smart App Control blocks the test binaries). Failures, and the coverage line of the summary.

## 2. Layering

References point toward Core only. Grep for violations:

- `src/Core` uses nothing of `Features`, `Infra` or `App.Api`, and talks to nothing (no `HttpClient`, no `DbContext`).
- `src/Features` uses nothing of `App.Api` or HTTP: no `Microsoft.AspNetCore.Http`, no `IResult`, no `TypedResults`.
- `src/App.Api/Resources` makes no decisions about the domain:
  - No `AppDbContext`, no `Infra` namespace.
  - No `if` or `switch` on domain state.
  - No `AppErrors` returned from an endpoint.
  - The endpoint maps HTTP to the request and the `Result` to HTTP.

## 3. Files and names (`docs/instructions/conventions.md`)

- **Endpoints:**
  - One endpoint per file in `Resources/<Area>/Endpoints`, named `<X>Endpoint`.
  - The body record and its `RequestValidator` in the same file; `<param>` docs on every body record parameter.
  - `<Area>Resource` in its own file.
- **Features:** one per file in `Features/<Area>`, with its request, its response (unless shared) and its `FeatureValidator`s.
- **Shared types:** a type used by two areas is in a `Shared` folder; a type used by one file is not a file of its own.
- **Type names:**
  - `<X>Request` and `<X>Response` (`<X>SummaryResponse` for page items; never `Item` or `Dto`).
  - `<X>Body`, `<X>Filter`.
- **Namespaces** follow folders.
- **Project files:** no `Version=` on a `PackageReference`. Versions live in `Directory.Packages.props`.
- **Style** the analyzers do not catch:
  - Braces on one-line bodies.
  - `!` instead of `is false`.
  - `if`/`else if` chains on one value instead of `switch`.
  - Declarations over 120 characters not wrapped.

## 4. The API surface

For each endpoint (`MinimalEndpoint<…>` classes), list:

| Endpoint | Route | Authorization | Logic | Bruno | Tests |
|---|---|---|---|---|---|

- **Authorization:**
  - The `RequireRoles`/`RequireScopes` of the endpoint and its group.
  - **none beyond sign-in** when there are neither. That is allowed, but the user should see it.
  - `AllowAnonymous` stands out.
- **Logic:** **stub** when the feature still throws `NotImplementedException`.
- **Bruno:** a request in `bruno/<Area>` for the route, and the folder in the table of `bruno/README.md`.
- **Tests:** a validator test, a feature test and an HTTP test exist (`/aur:add-tests` writes the missing ones).

Also:

- A creation without `.WithIdempotency()` is worth a note.
- So is a list without `.ProducesPage<…>()` or `.ProducesCursorPage<…>()`.

## 5. Settings and data

- **Secrets:** no secret in `appsettings.json`, `appsettings.Staging.json` or `appsettings.Production.json`: passwords, keys, tokens and client secrets are empty or `{{NAME}}`.
- **Development:** devsbx values only.
- **Container variables:** every `HttpDependencies` entry in the base file has its environment values, and `docker-compose.yaml` overrides what a container must reach by name.
- **Unique errors:** every unique index a client can collide with is mapped in `AddUniqueViolationErrors`.
- **Model vs. migrations:** if `tools/Tools.Migrations/History` exists, `make migration-check` reports no pending model changes. If it does not exist and there are entities, say that `make db-reset` creates `InitialDb`.

## 6. Changelog and leftovers

- **Changelog:** `CHANGELOG.md` has an `## [Unreleased]` entry describing the changes of the branch (`git diff main...HEAD --stat`) for a reader, not as commit messages (`docs/instructions/changelog.md`).
- **Leftovers of the archetype:**
  - `git grep -n -i archetype` finds only "started from the API archetype".
  - `git grep -n -i -E '\b(blog|playground|mailpit|github|randomuser)\b' -- . ':!CHANGELOG.md'` finds nothing unintended.
- **Docs:** links point to files that exist.
- **The reset's placeholder:** `tests/Tests.Integration/PlaceholderTests.cs` is gone once real integration tests exist.

## 7. Report

Group the findings:

- **Must fix:** build, format, tests, layering, secrets.
- **Should fix:** conventions, missing tests or Bruno requests, changelog.
- **For your information:** stubs, endpoints without authorization beyond sign-in, notes.

Give each one its file and line. Then propose the fixes and ask which to apply. With `--fix`, apply only the mechanical ones (format, missing `<param>` docs, Bruno folder rows) and list the rest.
