# Changelog

The app version is the bundled Grafana Alloy version. For what changed in
Alloy itself, see the
[Alloy release notes](https://github.com/grafana/alloy/releases).

Changes to the app itself are listed here.

## 1.22.1.1

- Removed the `level` label. It came from the journal priority, which Docker
  sets to "error" for everything a container writes to stderr, so most lines
  were labelled as errors. Use Loki's `detected_level` instead.

## 1.22.1

- Initial release with Grafana Alloy 1.22.1.
- Ships the host systemd journal to Loki with the labels `job`, `host`,
  `hostname`, `unit`, `syslog_identifier`, `container_name` and `level`.
- Optional basic auth and tenant ID for Loki.
