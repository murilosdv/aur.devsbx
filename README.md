# devsbx

Development infrastructure shared by every project in `d:\dev`: one of each, never one per project. A project that runs as a container brings its own `Dockerfile` and `docker-compose.yaml` and joins the `devsbx` network.

```
aur.devsbx/
  docker-compose.yaml
  config/<service>/        what a service reads, kept in the repo and never reset: keycloak/import, postgres/init
  data/<service>/          what a service writes, thrown away by make docker-reset: keycloak/h2
  claude/                  the Claude Code plugin aur (agent and skills for services made from the API archetype); this repository is its marketplace
```

```
docker compose up -d
```

Services have `restart: no` on purpose: nothing runs unless asked for. After a restart of the PC, WSL or Docker, start them again. A test run against a stopped devsbx fails with a message saying what to start.

## Services

| Service | Container | Reach it at | Notes |
|---|---|---|---|
| [PostgreSQL 19](https://hub.docker.com/_/postgres) | `sbx-postgres` | `127.0.0.1:5432`, `postgres` / `postgres` (`sbx-postgres:5432` in the network) | One server, one database per project. Use `127.0.0.1`, not `localhost` (resolves to `::1` first; WSL does not forward IPv6). Data is in the volume `devsbx-postgres`, because Postgres cannot chmod a Windows folder mounted in WSL. |
| [Keycloak 26.8](https://quay.io/repository/keycloak/keycloak) | `sbx-keycloak` | [http://127.0.0.1:8080](http://127.0.0.1:8080) (`sbx-keycloak:8080` in the network) | Admin `admin` / `admin`. The realm `aurorelabs` is imported the first time. |
| [Mailpit 1.34](https://hub.docker.com/r/axllent/mailpit) | `sbx-mailpit` | SMTP `127.0.0.1:1025` (`sbx-mailpit:1025` in the network), inbox at [http://127.0.0.1:8025](http://127.0.0.1:8025) | Takes every email and delivers none, so you read what an application sent. No sign-in, no encryption. |
| [SonarQube Community Build](https://hub.docker.com/_/sonarqube) | `sbx-sonarqube` | [http://127.0.0.1:9000](http://127.0.0.1:9000), `admin` / `admin` (changed on first login) | Static analysis. **Off by default:** `docker compose --profile sonar up -d`. Uses database `sonar` on the shared Postgres, created by `config/postgres/init/01-databases.sql`, run by `make postgres-init` (also needed on an existing volume). Analyse a project with `dotnet-sonarscanner` and a token made in the UI. |

**One issuer.** Keycloak has a fixed public URL (`KC_HOSTNAME=http://127.0.0.1:8080`), so every token says `iss=http://127.0.0.1:8080/realms/aurorelabs` whoever asked. From the host use `127.0.0.1:8080`; from a container use `sbx-keycloak:8080` to fetch metadata and keys (`IdentityProvider__AuthorityUrl`). Use `127.0.0.1`, not `localhost`.

**A new major PostgreSQL version** (18 to 19) does not start on the old data: each major keeps its data in its own folder of the volume (`18/docker`, `19/docker`) and the image refuses to start while the old one is there. Dump what you want to keep (`docker exec sbx-postgres pg_dump -U postgres -Fc sonar > sonar.dump`), move the old folder out of the way (or `make docker-reset`), start the new version, which runs `config/postgres/init` again, and restore (`pg_restore -U postgres -d sonar --clean --if-exists --no-owner`). Project databases need no dump: migrations and tests create them. Do not use a `pg_upgrade` image built on Debian: Alpine uses musl, and the cluster it creates carries glibc collation versions.

The network is `devsbx`, shared by every container: they reach each other by name (`sbx-postgres`, `sbx-keycloak`). Containers are named `sbx-*` and labeled `devsbx.role=infrastructure` and `devsbx.service=<name>`; the compose project is `devsbx`:
`docker ps --filter label=devsbx.role=infrastructure`.

## The realm `aurorelabs`

Apps authenticate with PKCE, client credentials or an API key. The realm has a client for each of the two Keycloak issues:

- `api-docs`: authorization code with PKCE, for the documentation page and any app with a person signing in. Users `alice` (reader) and `bob` (admin and editor), with the password equal to the name.
- `caller-alice`, `caller-bob`, `caller-carol`, `caller-dave`: client credentials, secret `local-dev-secret`. Roles are on the service accounts: `reader` for alice, carol and dave; `admin` and the client role `api:editor` for bob.
- `api`: the bearer-only audience. All callers get the scopes `api.read` and `api.write`. There is no password grant.

The projects' tests assume this realm.

## SonarQube analysis

SonarQube is off by default. To use it:

1. Start it and create its database once: `docker compose --profile sonar up -d`, then `make postgres-init`. It takes a minute; sign in at [http://127.0.0.1:9000](http://127.0.0.1:9000) (`admin` / `admin`, changed on first login).
2. Make a token for the project in **My Account > Security**, one per project so a leak is rotated on its own, and put it in the `.env` of the project as `SONAR_TOKEN` (the `.env.example` of the project has the placeholder). The projects next to it do this already; for another project, export it in the shell.
3. The scanner: the projects next to it bring it as a local .NET tool (`.config/dotnet-tools.json`), and `make sonar` restores it. For another project, install it once:

```
dotnet tool install --global dotnet-sonarscanner
```

An analysis is three steps around the build: `begin`, the build, `end`, which sends the result.

bash (Linux, macOS, WSL, Git Bash):

```
export SONAR_HOST=http://127.0.0.1:9000 SONAR_PROJECT_NAME=my-project SONAR_TOKEN=<token>

dotnet sonarscanner begin /k:"$SONAR_PROJECT_NAME" /d:sonar.host.url="$SONAR_HOST" /d:sonar.token="$SONAR_TOKEN"
dotnet build MySolution.slnx --no-incremental
dotnet sonarscanner end /d:sonar.token="$SONAR_TOKEN"
```

PowerShell (Windows):

```
$env:SONAR_HOST = "http://127.0.0.1:9000"; $env:SONAR_PROJECT_NAME = "my-project"; $env:SONAR_TOKEN = "<token>"

dotnet sonarscanner begin /k:"$env:SONAR_PROJECT_NAME" /d:sonar.host.url="$env:SONAR_HOST" /d:sonar.token="$env:SONAR_TOKEN"
dotnet build MySolution.slnx --no-incremental
dotnet sonarscanner end /d:sonar.token="$env:SONAR_TOKEN"
```

Use `127.0.0.1`, not `localhost`. If the build fails between `begin` and `end`, run `dotnet sonarscanner end` anyway (or the next `begin` complains) and fix the build.

`make sonar` in `aur.foundation` and in `aur.archetypes.api` does the whole round: starts the devsbx with SonarQube (`make docker-up PROFILE=sonar`, which waits until everything is healthy), `begin`, the build, the tests with coverage, `end`. It leaves SonarQube running, so the result can be read in the browser or through the API; `make sonar-down` removes it when you are done (its data stays in the database and the volumes). Do not run two analyses at the same time on the same SonarQube. The host and the project name are variables at the top of the Makefile; the token is `SONAR_TOKEN` in the `.env` of the project. The `.env.example` has the placeholder.

## Aspire Dashboard

[`sbx-aspire`](https://mcr.microsoft.com/en-us/product/dotnet/aspire-dashboard/about) takes traces, metrics and logs: UI at [http://127.0.0.1:18888](http://127.0.0.1:18888) (no sign-in), OTLP gRPC at `http://127.0.0.1:4317` (`http://sbx-aspire:18889` in the network). Point the app's `Telemetry:Otlp:Endpoint` there with protocol `Grpc`.

## Make

- `make postgres-init`: runs every script in `config/postgres/init` on `sbx-postgres`.
- `make docker-reset`: removes only what belongs to devsbx (the compose project and its `sbx-*` containers, its volumes, the `devsbx` network and the images of its services) and everything in `data/` (the Keycloak H2 database). Other containers, images and volumes stay; so does `config/` (realm import, Postgres scripts). Asks for confirmation; `FORCE=1` skips it.
- `make docker-reset PRUNE=1`: removes every container, image, volume, network and build cache in Docker, devsbx or not, and `data/`.
- `make sonar-down`: removes only the SonarQube container, when you are done reading the result; the rest of the devsbx keeps running.
- `make docker-up [PROFILE=sonar]`: starts the devsbx and waits until it is healthy (the same as `docker compose up -d --wait`, also from Windows through WSL); `PROFILE=sonar` adds SonarQube.
- From a project next to it (`aur.foundation`, `aur.archetypes.api`): `make sbx-up` and `make sbx-down` call `docker-up` and `docker-down` here, so the devsbx stays its own compose project.
- `make docker-down`: stops (does not remove) only the containers named `sbx-*` and `aur-*`. `PREFIX="app,another"` adds `app-*` and `another-*`; `REMOVE=Y` also removes them (volumes, images and networks stay).

## Claude Code

This repository is the Claude Code marketplace `aurore`, with one plugin, `aur`: the agent and skills that start a service from the API archetype and grow it (`/aur:reset`, `/aur:add-endpoint`, `/aur:check` and the rest). Install it once, in any Claude Code session, with `/plugin install aur --marketplace murilosdv/aur.devsbx`, and take later changes with `/plugin marketplace update aurore`. See [`claude/`](./claude/README.md).
