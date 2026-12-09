#!/usr/bin/env bash

# Checks that a container image uses FIPS 140-3 validated crypto, with established FIPS tools only:
# 1. OpenShift FIPS scan: Red Hat's scanner (openshift/check-payload, here openshift-fips-scan) checks every
#    executable uses a certified module: the system OpenSSL FIPS provider, or a certified embedded one such as the
#    Go Cryptographic Module. It relies on RHEL's rpm database, so the image must be RHEL-based (e.g. UBI).
# 2. OpenSSL: Chainguard's openssl-fips-test checks, through libcrypto, that the FIPS provider is available, used by
#    default, and blocks non-approved algorithms. The image must ship it (FIPS_CHECK_OPENSSL_FIPS_TEST), built against
#    the same base as its OpenSSL, as it loads the image's libcrypto.
# 3. Go: the Go toolchain's build info of each of FIPS_CHECK_GO_BINARIES records the Go Cryptographic Module built
#    in (GOFIPS140), which must be at least the first CMVP-validated version, as for OpenShift's FIPS scan.
# Needs docker, and openshift-fips-scan, rpm, go, skopeo, jq and tar: nix/fips-check.nix packages it as fips-check.sh,
# with these.
#
# Usage: fips-check.sh IMAGE
#   IMAGE  an image in the local docker daemon (optionally as docker-daemon:<image>), an image reference to pull,
#          or an OCI archive (e.g. from docker buildx build --output type=oci). Checked for the docker host's
#          platform.
#
# Env:
#   FIPS_CHECK_GO_BINARIES             comma separated paths of Go binaries in the image to check (default: none)
#   FIPS_CHECK_GO_FIPS_MIN_MODULE      minimum Go Cryptographic Module version (default: v1.0.0, CMVP #5247)
#   FIPS_CHECK_OPENSSL_FIPS_TEST       path of openssl-fips-test in the image (default: /usr/local/bin/openssl-fips-test)
#   FIPS_CHECK_ARTIFACTS               where the logs of the checks are written (default: $TMPDIR/fips-check)
#   FIPS_CHECK_OPENSHIFT_FIPS_SCAN_BIN the openshift-fips-scan binary (default: openshift-fips-scan)

set -euo pipefail

GO_BINARIES="${FIPS_CHECK_GO_BINARIES:-}"
GO_FIPS_MIN_MODULE="${FIPS_CHECK_GO_FIPS_MIN_MODULE:-v1.0.0}"
OPENSSL_FIPS_TEST="${FIPS_CHECK_OPENSSL_FIPS_TEST:-/usr/local/bin/openssl-fips-test}"
ARTIFACTS="${FIPS_CHECK_ARTIFACTS:-${TMPDIR:-/tmp}/fips-check}"
SCAN_BIN="${FIPS_CHECK_OPENSHIFT_FIPS_SCAN_BIN:-openshift-fips-scan}"
IMAGE="${1:?usage: $0 <image | docker-daemon:image | OCI archive>}"

missing=0
for bin in "$SCAN_BIN" rpm docker go skopeo jq tar; do
  if ! command -v "$bin" >/dev/null; then
    echo "$bin not found in PATH" >&2
    if [ "$bin" = "$SCAN_BIN" ]; then
      echo "  set FIPS_CHECK_OPENSHIFT_FIPS_SCAN_BIN to the openshift-fips-scan (openshift/check-payload) binary" >&2
    fi
    missing=1
  fi
done
[ "$missing" = 0 ] || exit 1
SCAN_BIN=$(command -v "$SCAN_BIN")

failures=0
pass() { echo "  ok:   $*"; }
fail() { echo "  FAIL: $*"; failures=$((failures + 1)); }
stage() { echo; echo "== $*"; }

tmp=$(mktemp -d)
cleanup=("rm -rf '$tmp'" "chmod -R u+w '$tmp'")
# In reverse order, e.g. the container before its image.
run_cleanup() { for ((i = ${#cleanup[@]} - 1; i >= 0; i--)); do eval "${cleanup[i]}" >/dev/null 2>&1 || true; done; }
trap run_cleanup EXIT

# Get the image into the docker daemon, which runs the checks.
if [ -f "$IMAGE" ]; then
  # An archive may have one entry per pushed name (same image), so pick one by its tag, if tagged.
  name=$(tar -xOf "$IMAGE" index.json | jq -r '.manifests[0].annotations["org.opencontainers.image.ref.name"] // empty')
  ref="fips-check:local-$$"
  skopeo copy -q "oci-archive:$IMAGE${name:+:$name}" "docker-daemon:$ref"
  cleanup+=("docker rmi '$ref'")
  IMAGE="$ref"
elif [[ "$IMAGE" == docker-daemon:* ]]; then
  IMAGE="${IMAGE#docker-daemon:}"
elif ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  docker pull -q "$IMAGE" >/dev/null
fi

# A container of the image to copy files out of. Its entrypoint is never run, so it needn't exist.
cid=$(docker create --entrypoint /fips-check-no-entrypoint "$IMAGE")
cleanup+=("docker rm '$cid'")
# Copies the image's file $1 to $2, following symlinks, if it exists.
image_file() { docker cp -q -L "$cid:$1" "$2" 2>/dev/null; }

rm -rf "$ARTIFACTS"
mkdir -p "$ARTIFACTS"
echo "Checking the FIPS 140-3 crypto of $IMAGE (logs in $ARTIFACTS)"

stage "OpenShift FIPS scan (openshift-fips-scan)"
if image_file /etc/redhat-release "$tmp/redhat-release"; then
  # Unpacked here, for the scanner to read the image's files and, with rpm, its package database.
  mkdir "$tmp/rootfs"
  docker export "$cid" | tar -x -C "$tmp/rootfs"
  if "$SCAN_BIN" scan local --verbose --path "$tmp/rootfs" --output-format table 2>&1 | tee "$ARTIFACTS/openshift-fips-scan.log"; then
    pass "every executable uses a certified FIPS module ($(head -n1 "$tmp/redhat-release"))"
  else
    fail "openshift-fips-scan found executables without a certified FIPS module:"
    awk '/Failure Report/ {p=1} /Success Report/ {p=0} p && /^\| / && !/EXECUTABLE NAME/ {print "         " $0}' \
      "$ARTIFACTS/openshift-fips-scan.log"
  fi
else
  fail "not a RHEL-based image (no /etc/redhat-release), which the OpenShift FIPS scan requires"
fi

stage "OpenSSL (openssl-fips-test)"
fips_test() { docker run --rm --entrypoint "$OPENSSL_FIPS_TEST" "$IMAGE"; }

# Only its core checks set its exit code. It also reports "weaknesses", e.g. HMAC keys under 112 bits, which are
# properties of the certified module rather than of the image, so they're only in its log.
if fips_test 2>&1 | tee "$ARTIFACTS/openssl-fips-test.log"; then
  pass "OpenSSL is FIPS-only by default: the FIPS provider is available, used by default and blocks HMAC-MD5"
else
  fail "OpenSSL isn't FIPS-only by default:"
  # Its own checks, or why it didn't run, e.g. the image doesn't ship it at FIPS_CHECK_OPENSSL_FIPS_TEST.
  { grep -E 'Check |Failed' "$ARTIFACTS/openssl-fips-test.log" || tail -n 5 "$ARTIFACTS/openssl-fips-test.log"; } \
    | sed 's/^[[:space:]]*/         /'
fi

stage "Go"
if [ -z "$GO_BINARIES" ]; then
  echo "  skipped: no FIPS_CHECK_GO_BINARIES"
fi
for binary in ${GO_BINARIES//,/ }; do
  local_bin="$tmp/go-binary"
  rm -f "$local_bin"
  if ! image_file "$binary" "$local_bin"; then
    fail "$binary: not found in the image"
    continue
  fi
  if ! buildinfo=$(go version -m "$local_bin" 2>&1); then
    fail "$binary: not a Go binary"
    continue
  fi
  module=$(awk -F= '$1 == "\tbuild\tGOFIPS140" {print $2}' <<<"$buildinfo")
  # The recorded version may have a suffix, e.g. v1.0.0-c2097c7c, so compare its leading vX.Y.Z.
  version=$(grep -oE '^v[0-9]+\.[0-9]+\.[0-9]+' <<<"$module" || true)
  if [ -n "$version" ] && [ "$(printf '%s\n' "$GO_FIPS_MIN_MODULE" "$version" | sort -V | head -n1)" = "$GO_FIPS_MIN_MODULE" ]; then
    pass "$binary: built with the Go Cryptographic Module $module (at least $GO_FIPS_MIN_MODULE)"
  else
    fail "$binary: built with GOFIPS140='$module', expected a Go Cryptographic Module of at least $GO_FIPS_MIN_MODULE"
  fi
done

echo
if [ "$failures" -gt 0 ]; then
  echo "fips-check FAILED for $IMAGE: $failures check(s) failed (logs in $ARTIFACTS)"
  exit 1
fi
echo "fips-check SUCCEEDED for $IMAGE (logs in $ARTIFACTS)"
