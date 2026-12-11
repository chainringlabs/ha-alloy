# Grafana Alloy for Home Assistant

A Home Assistant app (formerly "add-on") that ships every Home Assistant log
to [Grafana Loki](https://grafana.com/oss/loki/) using
[Grafana Alloy](https://grafana.com/docs/alloy/latest/).

It reads the host's systemd journal, which is where Home Assistant Core,
Supervisor, every app and the host OS all log, and pushes each entry to your
Loki server.

## Install

1. In Home Assistant, open **Settings → Apps → App store**.
2. Open the menu (⋮, top right) → **Repositories**.
3. Add `https://github.com/tgrecojr/ha-alloy`.
4. Install **Grafana Alloy**.
5. On the **Configuration** tab set **Loki push URL**, for example
   `http://loki.example.com:3100/loki/api/v1/push`, then start the app.

Options, labels and troubleshooting are in [alloy/DOCS.md](alloy/DOCS.md).

## How it stays current

- The app version equals the bundled Alloy version: app `1.22.1` ships
  Alloy `1.22.1`.
- [Renovate](.github/renovate.json) opens one PR per Alloy release that bumps
  the image in the `Dockerfile` and the version in `config.yaml` together.
  Minor and patch releases merge automatically once CI passes; major releases
  wait for review.
- [CI](.github/workflows/ci.yaml) lints the app, then runs an end-to-end test
  on amd64 and aarch64: it starts the built image next to a real Loki, writes
  marker entries to a systemd journal, and fails unless they arrive in Loki
  with the expected labels.
- Merges to `main` publish `ghcr.io/tgrecojr/ha-alloy:<version>`. Home
  Assistant then offers the update.

## Develop

Needs Docker (with Compose), `curl`, `jq` and `shellcheck`.

```sh
docker build -t ha-alloy:dev alloy
tests/e2e.sh ha-alloy:dev
shellcheck tests/e2e.sh alloy/rootfs/etc/services.d/alloy/*
```

To release a change that does not come with a new Alloy version, add a numeric
fourth component to `version` in `alloy/config.yaml` (`1.22.1.1`) and add a
`CHANGELOG.md` entry. Do not use a hyphen (`1.22.1-1`): Home Assistant reads
that as a pre-release older than `1.22.1` and never offers the update. The
next Renovate bump keeps the fourth component; remove it then.

## License

[MIT](LICENSE)
