# Docker is on the PATH, or only inside WSL
DOCKER := $(if $(shell command -v docker 2>/dev/null),docker,wsl -e docker)
COMPOSE := $(DOCKER) compose

# Scripts
SCRIPTS := bash scripts
PREFIX ?=
PROFILE ?=
PROFILE_FLAG := $(if $(PROFILE),--profile $(PROFILE))
SONAR_SERVICE := sbx-sonarqube

.PHONY: docker-up docker-down docker-stop-containers docker-reset sonar-down postgres-init

## Start and stop: PROFILE=sonar adds SonarQube; PREFIX="app,another" adds containers named app-* and another-* ##

docker-up:
	$(COMPOSE) $(PROFILE_FLAG) up -d --wait

docker-down:
	$(SCRIPTS)/docker-down.sh "$(PREFIX)"

docker-stop-containers:
	$(SCRIPTS)/docker-stop-containers.sh "$(PREFIX)"

sonar-down:
	$(COMPOSE) --profile sonar rm --stop --force $(SONAR_SERVICE)

## Reset: only what belongs to the devsbx; PRUNE=1 removes everything in Docker, FORCE=1 skips the confirmation ##

docker-reset:
	$(SCRIPTS)/docker-reset.sh $(if $(PRUNE),--prune)

## Database ##

postgres-init:
	$(SCRIPTS)/postgres-init.sh
