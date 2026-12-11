# ha-alloy

## Overview

A Home Assistant app (formerly "add-on") repository containing one app,
`alloy/`, which ships the host's systemd journal to Loki with Grafana Alloy.
The journal holds the logs of HA Core, Supervisor, every app and the host OS.

## Tech Stack

- Language: Bash (service scripts, tests), Alloy configuration syntax
- Framework: Home Assistant app on `ghcr.io/home-assistant/base-debian` (s6-overlay)
- Bundled software: Grafana Alloy, copied from the `grafana/alloy` image
- CI: GitHub Actions (shared `chainringlabs/ci` workflows where they fit), Home
  Assistant builder actions, Renovate (shared `chainringlabs/renovate-config`)

## Commands

- `docker build -t ha-alloy:dev alloy` — Build the app image
- `tests/e2e.sh ha-alloy:dev` — End-to-end test against a real Loki
- `shellcheck tests/e2e.sh alloy/rootfs/etc/services.d/alloy/*` — Lint shell
- `actionlint` — Lint workflows
- `docker run --rm -i hadolint/hadolint < alloy/Dockerfile` — Lint Dockerfile

## Architecture

- `repository.yaml` — Makes the repo installable as a Home Assistant app store.
- `alloy/config.yaml` — App manifest: options schema, `journald: true`, image name.
- `alloy/Dockerfile` — Copies the Alloy binary from `grafana/alloy` onto the HA
  Debian base. Debian, not Alpine, because Alloy needs glibc and libsystemd.
- `alloy/rootfs/etc/alloy/` — Static Alloy config. `journal.alloy` is the
  pipeline; `write/none.alloy` and `write/basic-auth.alloy` are the two Loki
  endpoint variants. All values come from `sys.env(...)`; nothing is templated.
- `alloy/rootfs/etc/services.d/alloy/run` — Reads `/data/options.json`, picks
  the write variant, exports the environment and starts Alloy. It does not call
  the Supervisor API, so the image runs outside Home Assistant for tests.
- `tests/` — `e2e.sh` drives `compose.yaml` (Loki, the app, and a fixture
  container that writes journal files with `systemd-journal-remote`).
- `.github/workflows/ci.yaml` — Workflow lint (shared `workflow-lint.yml`), app
  lint, e2e on amd64 and aarch64, then publish to GHCR on pushes to `main`.
  Publishing stays local: the shared `docker-publish.yml` is amd64-only and
  does not tag by app version, which Home Assistant needs.
- `.github/workflows/ghcr-retention.yml` — Calls the shared
  `ghcr-retention.yml` weekly for the three GHCR packages: keeps `latest` and
  the 5 most recent version tags.
- `.github/renovate.json` — Extends the shared preset (7-day cooldown,
  automerge of aged non-major updates). Local rules only tie the app version
  to the Alloy version; do not override the cooldown here.

### Rules that are easy to break

- `version` in `alloy/config.yaml` must equal the Alloy version in the
  `Dockerfile` `FROM` line (an optional fourth component such as `1.22.1.1` is allowed; never a hyphen
  suffix, which Home Assistant sorts as older). `tests/e2e.sh`
  enforces this, and Renovate bumps both in one PR. Do not change one alone.
- The published image tag is that version, and Home Assistant only offers an
  update when the version changes. A change users must receive needs a version
  change.
- The layout under `alloy/` is dictated by Home Assistant; there is no `src/`.
- Files under `rootfs/etc/services.d/alloy/` must keep their executable bit.
- Not tested in CI: real HAOS, and AppArmor (the app uses Supervisor's default
  profile).

## Environment Variables

None. The app is configured through Home Assistant options, and
`tests/e2e.sh` takes the image name as its argument.
