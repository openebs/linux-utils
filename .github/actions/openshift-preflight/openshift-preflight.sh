#!/usr/bin/env bash

# Runs OpenShift's preflight container certification checks on an image.
# Needs docker, and openshift-preflight, skopeo, jq and tar: nix/openshift-preflight.nix packages it as openshift-preflight.sh, with these.
#
# Usage: openshift-preflight.sh IMAGE
#   IMAGE  an image reference, an OCI archive (e.g. from docker buildx build --output type=oci),
#          or docker-daemon:<image> for an image in the local docker daemon.
#
# Env:
#   OPENSHIFT_PREFLIGHT_BIN               the openshift preflight binary (default: openshift-preflight)
#   OPENSHIFT_PREFLIGHT_PLATFORMS         platforms to check (default: the docker host's)
#   OPENSHIFT_PREFLIGHT_ALLOWED_FAILURES  comma separated checks allowed to fail (default: none)
#   OPENSHIFT_PREFLIGHT_ARTIFACTS         where openshift-preflight writes its logs and results (default: $TMPDIR/openshift-preflight)
#   OPENSHIFT_PREFLIGHT_REGISTRY_PORT     port of the throwaway local registry (default: 5000)

set -euo pipefail

OPENSHIFT_PREFLIGHT_BIN="${OPENSHIFT_PREFLIGHT_BIN:-openshift-preflight}"

missing=0
for bin in "$OPENSHIFT_PREFLIGHT_BIN" docker skopeo jq tar; do
  if ! command -v "$bin" >/dev/null; then
    echo "$bin not found in PATH" >&2
    if [ "$bin" = "$OPENSHIFT_PREFLIGHT_BIN" ]; then
      echo "  set OPENSHIFT_PREFLIGHT_BIN to the openshift preflight binary" >&2
    fi
    missing=1
  fi
done
[ "$missing" = 0 ] || exit 1

PLATFORMS="${OPENSHIFT_PREFLIGHT_PLATFORMS:-linux/$(docker version -f '{{.Server.Arch}}')}"
ALLOWED_FAILURES="${OPENSHIFT_PREFLIGHT_ALLOWED_FAILURES:-}"
ARTIFACTS="${OPENSHIFT_PREFLIGHT_ARTIFACTS:-${TMPDIR:-/tmp}/openshift-preflight}"
REGISTRY_PORT="${OPENSHIFT_PREFLIGHT_REGISTRY_PORT:-5000}"
REGISTRY="openshift-preflight-registry"
IMAGE="${1:?usage: $0 <image reference | OCI archive | docker-daemon:image>}"

# openshift-preflight only pulls from registries, so local images go through a throwaway one.
insecure=()
if [ -f "$IMAGE" ] || [[ "$IMAGE" == docker-daemon:* ]]; then
  docker run -d --rm -p "127.0.0.1:$REGISTRY_PORT:5000" --name "$REGISTRY" registry:2 >/dev/null
  trap 'docker stop "$REGISTRY" >/dev/null' EXIT
  ref="localhost:$REGISTRY_PORT/openshift-preflight:local"
  if [ -f "$IMAGE" ]; then
    # An archive may have one entry per pushed name (same image), so pick one by its tag, if tagged.
    name=$(tar -xOf "$IMAGE" index.json | jq -r '.manifests[0].annotations["org.opencontainers.image.ref.name"] // empty')
    skopeo copy -q --all --dest-tls-verify=false "oci-archive:$IMAGE${name:+:$name}" "docker://$ref"
  else
    skopeo copy -q --dest-tls-verify=false "$IMAGE" "docker://$ref"
  fi
  IMAGE="$ref"
  insecure=(--insecure)
fi

rm -rf "$ARTIFACTS"
mkdir -p "$ARTIFACTS"
failed=()
for platform in ${PLATFORMS//,/ }; do
  arch="${platform#linux/}"
  mkdir -p "$ARTIFACTS/$arch"
  echo "Running openshift-preflight on $IMAGE for $arch"
  PFLT_ARTIFACTS="$ARTIFACTS" PFLT_LOGFILE="$ARTIFACTS/$arch/openshift-preflight.log" \
    "$OPENSHIFT_PREFLIGHT_BIN" check container "$IMAGE" --platform "$arch" "${insecure[@]}" >/dev/null
  # openshift-preflight exits 0 even when checks fail, so go by the results instead.
  unexpected=$(jq -r --arg allowed "$ALLOWED_FAILURES" \
    '($allowed | split(",")) as $ok | (.results.failed + .results.errors)[].name | select(IN($ok[]) | not)' "$ARTIFACTS/$arch/results.json")
  if [ -n "$unexpected" ]; then
    echo "openshift-preflight failed for $arch: ${unexpected//$'\n'/, }"
    grep -m 20 'found disallowed modification' "$ARTIFACTS/$arch/openshift-preflight.log" || true
    failed+=("$arch")
  else
    echo "openshift-preflight passed for $arch (allowed failures: ${ALLOWED_FAILURES:-none})"
  fi
done

if [ ${#failed[@]} -gt 0 ]; then
  echo "openshift-preflight FAILED for: ${failed[*]} (results in $ARTIFACTS)"
  exit 1
fi
echo "openshift-preflight SUCCEEDED for: ${PLATFORMS//,/ } (results in $ARTIFACTS)"
