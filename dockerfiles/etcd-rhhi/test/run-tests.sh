#!/usr/bin/env bash
#
# Pre-push smoke tests for the OpenEBS etcd RHHI image.
#
#   1. 3-node cluster from Bitnami's docker-compose-cluster.yml example:
#      every member healthy and started by the Bitnami scripts, 3 members
#      listed, a key written on one member is read back on every member.
#   2. Single node as an arbitrary UID with GID 0 (how OpenShift runs it):
#      healthy, started by the Bitnami scripts, put/get works.
#
# Usage: run-tests.sh <image>
# Needs docker with the compose plugin. Cleans up after itself.

set -o errexit -o nounset -o pipefail

IMAGE="${1:?usage: $0 <image>}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="$DIR/docker-compose-cluster.yml"
PROJECT="etcd-rhhi-test-$$"
UID_CONTAINER="${PROJECT}-uid"
TIMEOUT="${TEST_TIMEOUT:-60}"

export ETCD_IMAGE="$IMAGE"
compose() { docker compose -p "$PROJECT" -f "$COMPOSE_FILE" "$@"; }

log()  { echo "==> $*"; }
fail() { echo "::error::$*" >&2; exit 1; }

cleanup() {
    local rc=$?
    if [ "$rc" -ne 0 ]; then
        echo "---- logs (tests failed) ----"
        compose logs --no-color 2>/dev/null | tail -n 200 || true
        docker logs "$UID_CONTAINER" 2>&1 | tail -n 100 || true
    fi
    compose down --volumes --remove-orphans >/dev/null 2>&1 || true
    docker rm -f "$UID_CONTAINER" >/dev/null 2>&1 || true
    exit "$rc"
}
trap cleanup EXIT

# wait_healthy <description> <command...>: retry the command until it succeeds.
wait_healthy() {
    local what="$1"; shift
    local i
    for ((i = 0; i < TIMEOUT; i++)); do
        if "$@" >/dev/null 2>&1; then
            log "$what is healthy"
            return 0
        fi
        sleep 1
    done
    fail "$what not healthy after ${TIMEOUT}s"
}

# assert_bitnami <name> <logs-cmd...> -- <exec-cmd...>
# The ETCD_* variables are also read by plain etcd, so health and put/get alone
# would pass on Red Hat's base image too. These checks pass only when etcd was
# started by the Bitnami scripts: their log lines, and the data dir they set.
assert_bitnami() {
    local name="$1"; shift
    local logs_cmd=() exec_cmd=()
    while [ "$1" != "--" ]; do logs_cmd+=("$1"); shift; done
    shift
    exec_cmd=("$@")

    local logs
    logs="$("${logs_cmd[@]}" 2>&1)"
    grep -qF '** etcd setup finished! **' <<<"$logs" || fail "$name: Bitnami entrypoint did not finish setup"
    grep -qF '** Starting etcd **' <<<"$logs" || fail "$name: etcd was not started by Bitnami's run.sh"
    "${exec_cmd[@]}" test -d /bitnami/etcd/data/member \
        || fail "$name: no etcd data in /bitnami/etcd/data (Bitnami ETCD_DATA_DIR not used)"
    log "$name was set up and started by the Bitnami scripts"
}

key="k-$(date +%s)-$$"
value="v-$RANDOM"

############################################################################
# 1. 3-node cluster
############################################################################
log "starting 3-node cluster from $(basename "$COMPOSE_FILE") with $IMAGE"
compose up -d --quiet-pull

for n in etcd1 etcd2 etcd3; do
    wait_healthy "$n" compose exec -T "$n" etcdctl endpoint health
    assert_bitnami "$n" compose logs --no-color "$n" -- compose exec -T "$n"
done

members="$(compose exec -T etcd1 etcdctl member list | grep -c ', started, ' || true)"
[ "$members" -eq 3 ] || fail "expected 3 started members, got $members"
log "member list shows 3 started members"

compose exec -T etcd1 etcdctl put "$key" "$value" >/dev/null
for n in etcd1 etcd2 etcd3; do
    got="$(compose exec -T "$n" etcdctl get "$key" --print-value-only)"
    [ "$got" = "$value" ] || fail "$n returned '$got' for $key, expected '$value'"
done
log "put on etcd1, read back on etcd1, etcd2 and etcd3"

compose down --volumes --remove-orphans >/dev/null

############################################################################
# 2. arbitrary UID, GID 0 (OpenShift restricted SCC)
############################################################################
log "starting single node as UID 123456, GID 0"
docker run -d --name "$UID_CONTAINER" --user 123456:0 \
    -e ALLOW_NONE_AUTHENTICATION=yes "$IMAGE" >/dev/null

wait_healthy "arbitrary-UID node" docker exec "$UID_CONTAINER" etcdctl endpoint health
assert_bitnami "arbitrary-UID node" docker logs "$UID_CONTAINER" -- docker exec "$UID_CONTAINER"

docker exec "$UID_CONTAINER" etcdctl put "$key" "$value" >/dev/null
got="$(docker exec "$UID_CONTAINER" etcdctl get "$key" --print-value-only)"
[ "$got" = "$value" ] || fail "arbitrary-UID node returned '$got' for $key, expected '$value'"
log "put/get works as an arbitrary UID"

log "all tests passed"
