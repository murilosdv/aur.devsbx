# Changelog

What changes for whoever runs the devsbx, one entry per release. Releases are published from `main` (see [Releases](./README.md#releases)), newest first, as `vYYYY.N`.

A pull request that changes the devsbx adds its lines under `## [Unreleased]`; once the release is published, that heading becomes its version and date. Only what someone using the devsbx would notice: a service added, removed or upgraded, a port, a password, a behavior. Not the workflow, the docs or the repository itself.

## [Unreleased]

---

## [2026.1] - 2026-12-28

### Added

- Releases: `devsbx.zip` (`docker-compose.yaml` and `config/`), which aurore downloads to `~/.aurore/devsbx`, so no project needs a clone.
- `sbx-prepare` and `sbx-configure`: one step before the services, one after; `config/configure/<service>.sh` configures a service once it runs.
- SonarQube's admin password is set to `DevSbx-Admin-1` before the first sign-in, so SonarQube never asks to change it.
- Labels aurore reads: `devsbx.step` and `devsbx.admin.user` / `devsbx.admin.password`.

### Changed

- `sbx-postgres-init` is now `sbx-prepare`, and no longer tied to the `sonar` profile.
- Keycloak keeps its data in the volume `devsbx-keycloak-data` instead of `data/` in the clone.

### Removed

- The Makefile and `scripts/`: `aurore devsbx` replaces them (`up`, `down`, `reset`, `status`).
- The Claude Code plugin `aur` and its marketplace.
