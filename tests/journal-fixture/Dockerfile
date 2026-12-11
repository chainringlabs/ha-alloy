# Writes journal files for tests/e2e.sh without needing systemd on the host.
# systemd-journal-remote converts journal export format on stdin into a real
# journal file, in the compact format current HAOS uses.
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

# hadolint ignore=DL3008
RUN apt-get update \
    && apt-get install -y --no-install-recommends systemd-journal-remote \
    && rm -rf /var/lib/apt/lists/*

ENTRYPOINT ["/usr/lib/systemd/systemd-journal-remote", "--split-mode=none"]
