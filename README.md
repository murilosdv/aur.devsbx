# devsbx

Development infrastructure shared by every project: one of each, never one per project. A project that runs as a container brings its own `Dockerfile` and `docker-compose.yaml` and joins the `devsbx` network.

The devsbx belongs to the machine, not to a project. [aurore](https://github.com/murilosdv/aur.cli) downloads its latest release to `~/.aurore/devsbx` the first time a command needs it, and drives it from any folder:

```
aurore devsbx up [services]      start the services named; without names, those the project's .aurore lists
aurore devsbx status             every service, its state, health and ports, and the release in use
aurore devsbx update             take the latest release; running services are recreated, data is kept
aurore devsbx export             save chosen databases and realms to ~/.aurore/export
aurore devsbx import [file]      put an export back; without a file, asks which
aurore devsbx reset [services]   delete the services named, with their data; without names, the whole devsbx
```

A project lists the services it needs in its `.aurore` (`"devsbx": ["postgres", "sonarqube"]`); `aurore devsbx services` chooses them.

```
aur.devsbx/
  docker-compose.yaml        the services, in sections: databases, identity, email, code quality, observability, steps
  config/<service>/          what a service reads: keycloak/import, postgres/init
  config/configure/          one script per service, run after it starts
  version.json               the release version (semver), and what breaks in a major one
  .github/workflows/         checks every pull request; publishes a release from main
```

Services have `restart: no` on purpose: nothing runs unless asked for. After a restart of the PC, WSL or Docker, start them again. A test run against a stopped devsbx fails with a message saying what to start.

## Services

| Service | Container | Reach it at | Notes |
|---|---|---|---|
| [PostgreSQL 19](https://hub.docker.com/_/postgres) | `sbx-postgres` | `127.0.0.1:5432`, `postgres` / `postgres` (`sbx-postgres:5432` in the network) | One server, one database per project. Use `127.0.0.1`, not `localhost` (resolves to `::1` first; WSL does not forward IPv6). Data is in the volume `devsbx-postgres`, because Postgres cannot chmod a Windows folder mounted in WSL. |
| [Keycloak 26.8](https://quay.io/repository/keycloak/keycloak) | `sbx-keycloak` | [http://127.0.0.1:8080](http://127.0.0.1:8080) (`sbx-keycloak:8080` in the network) | Admin `admin` / `admin`. The realm `aurorelabs` is imported the first time. |
| [Mailpit 1.34](https://hub.docker.com/r/axllent/mailpit) | `sbx-mailpit` | SMTP `127.0.0.1:1025` (`sbx-mailpit:1025` in the network), inbox at [http://127.0.0.1:8025](http://127.0.0.1:8025) | Takes every email and delivers none, so you read what an application sent. No sign-in, no encryption. |
| [SonarQube Community Build](https://hub.docker.com/_/sonarqube) | `sbx-sonarqube` | [http://127.0.0.1:9000](http://127.0.0.1:9000), `admin` / `DevSbx-Admin-1` | Static analysis, in the profile `sonar`. Uses the database `sonar` on the shared Postgres. Its admin password is set before the first sign-in, so SonarQube never asks to change it. |
| [Aspire Dashboard 13.6](https://mcr.microsoft.com/en-us/product/dotnet/aspire-dashboard/about) | `sbx-aspire` | UI at [http://127.0.0.1:18888](http://127.0.0.1:18888) (no sign-in), OTLP gRPC at `http://127.0.0.1:4317` (`http://sbx-aspire:18889` in the network) | Traces, metrics and logs. Point the app's `Telemetry:Otlp:Endpoint` there with protocol `Grpc`. |

**One issuer.** Keycloak has a fixed public URL (`KC_HOSTNAME=http://127.0.0.1:8080`), so every token says `iss=http://127.0.0.1:8080/realms/aurorelabs` whoever asked. From the host use `127.0.0.1:8080`; from a container use `sbx-keycloak:8080` to fetch metadata and keys (`IdentityProvider__AuthorityUrl`). Use `127.0.0.1`, not `localhost`.

A project that runs its own containers joins the network `devsbx` and reaches the services by container name (`sbx-postgres:5432`, `sbx-keycloak:8080`).

## Export and import

`aurore devsbx export` asks which services to export (Postgres, Keycloak), then which of their databases or realms, and writes one file to `~/.aurore/export`: `devsbx-<date>.aurbkp`, a zip with a `manifest.json`, a `.sql` dump per database (with the roles) and a `.json` per realm (with its users). SonarQube's data is the database `sonar`. Keycloak stops while its realms are read. Mailpit is not exported: it keeps no volume, so its emails are gone on every recreate anyway.

`aurore devsbx import` asks which export and which of its parts, then replaces them: a database is dropped and created again, a realm is replaced. The dumps are plain SQL, so they load into a newer Postgres; that is how a major update keeps its data.

## Steps

Two containers set the services up; neither is a service to choose, and each is safe to run again.

- `sbx-prepare` runs every script in `config/postgres/init` on the shared Postgres before a service that needs it starts, so its database exists even on a volume made before the script. SonarQube waits for it.
- `sbx-configure` runs `config/configure/<service>.sh` for each service named (`docker compose run --rm sbx-configure sonarqube`), or every script when none is. A script skips a service that is not running. aurore runs it after every start. `sonarqube.sh` replaces `admin` / `admin` with `DevSbx-Admin-1`.

To configure another service, add `config/configure/<service>.sh`, named after its `devsbx.service` label.

## Labels aurore reads

| Label | On | Meaning |
|---|---|---|
| `devsbx.service: <name>` | a service | A service to choose, by that name (`postgres`, `sonarqube`). Unique. |
| `devsbx.step: configure` | `sbx-configure` | The step aurore runs after it starts services. Exactly one. |
| `devsbx.admin.user`, `devsbx.admin.password` | a service | How aurore signs in to it as admin (`aurore cs sonarqube setup`). Always together. |

## The realm `aurorelabs`

Apps authenticate with PKCE, client credentials or an API key. The realm has a client for each of the two Keycloak issues:

- `api-docs`: authorization code with PKCE, for the documentation page and any app with a person signing in. Users `alice` (reader) and `bob` (admin and editor), with the password equal to the name.
- `caller-alice`, `caller-bob`, `caller-carol`, `caller-dave`: client credentials, secret `local-dev-secret`. Roles are on the service accounts: `reader` for alice, carol and dave; `admin` and the client role `api:editor` for bob.
- `api`: the bearer-only audience. All callers get the scopes `api.read` and `api.write`. There is no password grant.

The projects' tests assume this realm.

## SonarQube analysis

In a project whose `.aurore` uses SonarQube:

```
aurore cs sonarqube setup        starts SonarQube, creates the project, saves its analysis token in .env
aurore cs sonarqube analyze      builds, runs the tests with coverage and publishes the analysis
```

For another project, by hand: sign in at [http://127.0.0.1:9000](http://127.0.0.1:9000) (`admin` / `DevSbx-Admin-1`), make a token in **My Account > Security**, one per project so a leak is rotated on its own, and run the scanner around the build:

```
dotnet tool install --global dotnet-sonarscanner

dotnet sonarscanner begin /k:"my-project" /d:sonar.host.url="http://127.0.0.1:9000" /d:sonar.token="<token>"
dotnet build MySolution.slnx --no-incremental
dotnet sonarscanner end /d:sonar.token="<token>"
```

Use `127.0.0.1`, not `localhost`. If the build fails between `begin` and `end`, run `dotnet sonarscanner end` anyway (or the next `begin` complains) and fix the build. Do not run two analyses at the same time on the same SonarQube.

## Releases

Every push to `main` that changes `docker-compose.yaml`, `config/` or `version.json` publishes the release `v<version>` from `version.json`, with `devsbx.zip` holding only those. The version is semver:

- **major**: data does not survive a plain update (a new major Postgres, a volume that moves). `breaking` says what, and `aurore devsbx update` shows it and offers, one question at a time, to export, reset, update and import.
- **minor**: a service or a step added.
- **patch**: a script or a setting fixed.

A pull request that changes `docker-compose.yaml` or `config/` must raise the version, and a major one must fill `breaking` (only a major one may). The workflow also checks the compose file, the labels above, the scripts (shellcheck) and the JSON files, then starts every service, runs the configure step and signs in to SonarQube with the admin password.

To work on the devsbx itself, point aurore at your clone; every devsbx command then warns that it is local:

```
aurore devsbx use local ~/git/aur.devsbx
aurore devsbx use remote         back to the releases
```

Without aurore, from a clone: `docker compose --profile sonar up -d --wait`, then `docker compose run --rm sbx-configure`.

## Project

- [Changelog](./CHANGELOG.md)
- [License](./LICENSE) ([MIT](https://mit-license.org))
