# Grafana Alloy

Ships all Home Assistant logs to a [Loki](https://grafana.com/oss/loki/)
server. The app reads the host's systemd journal, which contains the logs of
Home Assistant Core, Supervisor, every app and the host OS.

## Configuration

| Option | Required | Default | Description |
|--------|----------|---------|-------------|
| `loki_url` | yes | | Full push URL, e.g. `http://loki.example.com:3100/loki/api/v1/push` |
| `host_label` | yes | `homeassistant` | Value of the `host` label on every log line |
| `log_level` | yes | `info` | Verbosity of Alloy's own logs: `debug`, `info`, `warn`, `error` |
| `loki_username` | no | | Basic auth username. Set together with `loki_password` |
| `loki_password` | no | | Basic auth password |
| `loki_tenant_id` | no | | Sent as `X-Scope-OrgID` for multi-tenant Loki |

Leave the three optional settings empty if your Loki has no authentication.

## Labels

| Label | Value |
|-------|-------|
| `job` | `journal` |
| `host` | the `host_label` option |
| `hostname` | the machine's hostname |
| `unit` | systemd unit, e.g. `docker.service` |
| `syslog_identifier` | process or container identifier |
| `container_name` | Docker container: `homeassistant`, `hassio_supervisor`, `addon_<slug>`, … |

Example queries:

```logql
{host="homeassistant", container_name="homeassistant"}
{host="homeassistant", container_name="hassio_supervisor"} |= "ERROR"
{host="homeassistant"} | detected_level="error"
```

There is no `level` label. Docker records everything a container writes to
stderr as journal priority "error", so the priority is not a reliable severity.
Loki detects the level from the log text instead and exposes it as
`detected_level`.

## Behavior

- On first start the app ships the last 12 hours of the journal. After that it
  remembers its position across restarts and updates.
- If Loki is unreachable, Alloy retries and resumes when it returns.
- The image has a Docker health check on Alloy's readiness endpoint. With
  **Watchdog** enabled on the app's Info tab, Supervisor restarts the app when
  it turns unhealthy.

## Debug UI

Alloy has a web UI that shows the pipeline and component health. It has no
authentication, so the port is not published by default. To use it, set a host
port for `12345/tcp` under **Configuration → Network**, then open
`http://<home-assistant-ip>:<port>`.

## Troubleshooting

- **No logs in Loki.** Check the app's **Log** tab. A wrong URL or unreachable
  server shows up there as repeated send errors from `loki.write`.
- **The app stops right after starting.** `loki_url` is empty, or only one of
  `loki_username` / `loki_password` is set. The log says which.
- **Loki rejects entries as too old on first start.** The 12-hour backlog
  contains entries older than your Loki accepts. This stops once the backlog
  has been read.

## Support

Open an issue at <https://github.com/chainringlabs/ha-alloy/issues>.
