# The Alloy binary is copied from the official image. Renovate tracks this tag
# and digest, and bumps `version` in config.yaml in the same PR.
FROM grafana/alloy:v1.23.0@sha256:b209f37fad4426ba7ce4bc9911a5b4db3d369502543558845c7d3699fd48fb74 AS alloy

# Debian rather than the Alpine base: Alloy is a glibc binary and loads
# libsystemd at runtime to read the journal. The base ships s6-overlay,
# libsystemd, jq and curl, so nothing needs installing.
FROM ghcr.io/home-assistant/base-debian:trixie@sha256:a7e1db1748f4b3c2d5c01d680f5f85ab32bfd3a0d320d1a9647e6a74e049ed9e

COPY --from=alloy /bin/alloy /usr/bin/alloy
COPY rootfs /

# Runs as root: s6-overlay requires it and the host journal is root-readable only.

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD ["curl", "-fsS", "http://127.0.0.1:12345/-/ready"]

LABEL \
    org.opencontainers.image.title="Home Assistant App: Grafana Alloy" \
    org.opencontainers.image.description="Ship Home Assistant logs to Loki with Grafana Alloy" \
    org.opencontainers.image.source="https://github.com/chainringlabs/ha-alloy" \
    org.opencontainers.image.licenses="MIT"
