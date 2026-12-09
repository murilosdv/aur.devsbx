[devsbx](../README.md)

# Claude Code kit for the API archetype

An agent and skills for [Claude Code](https://claude.com/claude-code) that start a service from `aur.archetypes.api` and grow it the way the archetype does things. They are the plugin `aur` of the marketplace `aurore`, which is this repository ([`.claude-plugin/marketplace.json`](../.claude-plugin/marketplace.json)), so every developer gets the same ones.

```
/plugin install aur --marketplace murilosdv/aur.devsbx    # once: adds the marketplace and installs the plugin
/plugin marketplace update aurore                          # later: takes what was pushed to the devsbx since
/plugin uninstall aur@aurore                               # removes it
```

The plugin has no version, so an update takes the latest commit of `main`. To try a change before pushing it, start Claude Code with `--plugin-dir d:/dev/aur.devsbx/claude`.

## Skills

Type them as slash commands in a service's folder (`/aur:add-endpoint Orders POST CreateOrder`). Claude also picks one when the request matches its description.

| Skill | Does |
|---|---|
| `/aur:reset <Name>` | Once, on a fresh copy of the archetype: deletes the blog, the playground, the email service, the HTTP dependency examples, the migrations and the test support, and keeps the host, settings, authentication, database wiring and Bruno sign-in. Then renames the solution, namespaces, database, containers and docs to `<Name>`. Ends with a service that builds and passes its tests (8, one a placeholder) with no domain. |
| `/aur:add-endpoint` | One endpoint without logic: the feature (request, response, a handler that throws `NotImplementedException`), the endpoint (route, body, request validator), the resource group when the area is new, the Bruno request. No roles or scopes: those are yours, per endpoint. |
| `/aur:add-entity` | An entity, its limits, its EF configuration (lengths, named unique indexes, relationships), the `DbSet`, and the conflict error of a unique value clients can collide with. Tells you to run `make db-reset`; does not run it. |
| `/aur:add-error` | An `ApplicationError` in `AppErrors` with a stable code, and the `FeatureValidator` when the rule reads the database. |
| `/aur:add-setting` | A settings section: record, validator (with production rules), the four `appsettings` files with secrets as `{{NAME}}`, and its validator tests. |
| `/aur:add-http-dependency` | A call to another service: settings per environment, registration with resilience and authentication (none, API key, bearer token, client credentials, custom handler), a typed client and its unit tests. |
| `/aur:add-tests` | Finds what has no test and writes it: validators (unit), features (PostgreSQL), endpoints (HTTP with real Keycloak tokens), clients and settings validators. Brings in the fixtures and helpers with the first test that needs them. Skips stubs that still throw. |
| `/aur:check` | Before a commit or release: build, format, tests, layering, conventions, a table of every endpoint (authorization, stub or not, Bruno, tests), secrets in the settings, changelog, leftovers of the archetype. Fixes only what you approve. |

## Agent

`aur:service-builder` knows the layering and uses the skills in order. Hand it a whole job, for example "reset this copy into the Orders service, then add create, get and list orders with an Order entity". Ask Claude to use the agent, or pick it in `/agents`.

## A new service

1. Copy `aur.archetypes.api` to `d:\dev\aur.<name>.api` and make a first commit, so the reset can be undone.
2. `/aur:reset <Name>`.
3. `/aur:add-entity`, `/aur:add-endpoint` and the rest, as you go.
4. Write the logic in the features' `ExecuteAsync`, and the authorization on the endpoints.
5. `/aur:add-tests`, then `/aur:check`.

The skills follow the archetype as it is. When the archetype changes (a convention, a fixture, a file the reset deletes), update the skill here in the same change.
