#!/usr/bin/env bash
# End-to-end test: runs the app image next to a real Loki, writes marker
# entries to a journal, and fails unless they arrive in Loki with the expected
# labels.
#
# Usage: tests/e2e.sh <image>     (or set APP_IMAGE)
# Needs: docker with compose, curl, jq.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

export APP_IMAGE="${1:-${APP_IMAGE:-}}"
if [[ -z "${APP_IMAGE}" ]]; then
    echo "usage: $0 <image>  (or set APP_IMAGE)" >&2
    exit 2
fi

readonly TIMEOUT_SECONDS=90
failed=0

fail() {
    echo "FAIL: $*" >&2
    failed=1
}

cleanup() {
    if [[ "${failed}" -ne 0 ]]; then
        echo "--- app logs ---" >&2
        docker compose logs --no-color --tail=80 app >&2 || true
    fi
    docker compose --profile tools down --volumes --remove-orphans >/dev/null 2>&1 || true
}
trap cleanup EXIT

# --- The app version must equal the bundled Alloy version -------------------

config_version=$(sed -n 's/^version: "\(.*\)"$/\1/p' ../alloy/config.yaml)
image_version=$(docker run --rm --entrypoint alloy "${APP_IMAGE}" --version \
    | sed -n 's/^alloy, version v\([^ ]*\).*/\1/p')
# An app-only release adds a fourth component, e.g. 1.22.1.1. A hyphen suffix
# (1.22.1-1) is rejected: Home Assistant reads it as a pre-release that is
# older than 1.22.1 and never offers it as an update.
if [[ ! "${config_version}" =~ ^([0-9]+\.[0-9]+\.[0-9]+)(\.[0-9]+)?$ ]]; then
    fail "config.yaml version '${config_version}' must look like 1.2.3 or 1.2.3.4"
    exit 1
fi
if [[ "${BASH_REMATCH[1]}" != "${image_version}" ]]; then
    fail "config.yaml version '${config_version}' does not match Alloy '${image_version}' in the image"
    exit 1
fi
echo "ok: app version ${config_version} matches Alloy ${image_version}"

# --- Start Loki --------------------------------------------------------------

docker compose build --quiet journal-fixture
docker compose up --detach --quiet-pull loki

loki="http://$(docker compose port loki 3100)"
for ((i = 0; i < TIMEOUT_SECONDS; i++)); do
    # /ready returns 503 until Loki can take writes.
    if curl -fsS "${loki}/ready" >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
curl -fsS "${loki}/ready" >/dev/null || { fail "Loki did not become ready"; exit 1; }
echo "ok: Loki is ready at ${loki}"

# --- Scenarios ---------------------------------------------------------------

# Writes one journal entry shaped like a HAOS container log line.
write_journal_entry() {
    local name="$1" message="$2"
    docker compose run --rm --no-deps -T journal-fixture \
        --output="/journal/${name}.journal" - >/dev/null 2>&1 <<ENTRY
__REALTIME_TIMESTAMP=$(date +%s)000000
__MONOTONIC_TIMESTAMP=1000000
_BOOT_ID=0123456789abcdef0123456789abcdef
_MACHINE_ID=fedcba9876543210fedcba9876543210
_HOSTNAME=homeassistant
_TRANSPORT=journal
_SYSTEMD_UNIT=docker.service
SYSLOG_IDENTIFIER=homeassistant
CONTAINER_NAME=homeassistant
PRIORITY=4
MESSAGE=${message}

ENTRY
}

# Prints the label set of the first stream matching the marker, or nothing.
query_loki() {
    local host="$1" marker="$2" tenant="$3"
    curl -fsS -G "${loki}/loki/api/v1/query_range" \
        ${tenant:+-H "X-Scope-OrgID: ${tenant}"} \
        --data-urlencode "query={job=\"journal\", host=\"${host}\"} |= \"${marker}\"" \
        --data-urlencode "since=1h" \
        | jq -c '.data.result[0].stream // empty'
}

run_scenario() {
    local name="$1"
    export OPTIONS_FILE="./fixtures/options-${name}.json"
    local host tenant marker labels=""
    host=$(jq -r '.host_label' "${OPTIONS_FILE}")
    tenant=$(jq -r '.loki_tenant_id // empty' "${OPTIONS_FILE}")
    marker="e2e-marker-${name}-${RANDOM}${RANDOM}"

    echo "--- scenario: ${name} ---"
    write_journal_entry "${name}" "${marker}"
    docker compose up --detach --force-recreate --no-deps app >/dev/null 2>&1

    for ((i = 0; i < TIMEOUT_SECONDS; i++)); do
        labels=$(query_loki "${host}" "${marker}" "${tenant}" || true)
        [[ -n "${labels}" ]] && break
        sleep 1
    done
    if [[ -z "${labels}" ]]; then
        fail "${name}: marker did not reach Loki within ${TIMEOUT_SECONDS}s"
        return
    fi
    echo "ok: ${name}: marker reached Loki after ~${i}s"

    local expected='{"unit":"docker.service","hostname":"homeassistant","syslog_identifier":"homeassistant","container_name":"homeassistant"}'
    if jq -e --argjson want "${expected}" 'contains($want)' <<<"${labels}" >/dev/null; then
        echo "ok: ${name}: labels are correct"
    else
        fail "${name}: unexpected labels: ${labels}"
    fi
    # Journal priority must not become a level label; see journal.alloy.
    if jq -e 'has("level")' <<<"${labels}" >/dev/null; then
        fail "${name}: stream has a level label: ${labels}"
    fi

    # The endpoint the Docker HEALTHCHECK polls.
    if docker compose exec -T app curl -fsS http://127.0.0.1:12345/-/ready >/dev/null; then
        echo "ok: ${name}: /-/ready responds"
    else
        fail "${name}: /-/ready did not respond"
    fi
}

run_scenario no-auth
run_scenario basic-auth

if [[ "${failed}" -ne 0 ]]; then
    echo "E2E FAILED" >&2
    exit 1
fi
echo "E2E PASSED"
