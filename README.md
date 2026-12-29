# linux-utils

[![CI](https://github.com/openebs/linux-utils/actions/workflows/pull_request.yml/badge.svg)](https://github.com/openebs/linux-utils/actions/workflows/pull_request.yml)
[![Slack](https://img.shields.io/badge/chat-slack-ff1493.svg?style=flat-square)](https://kubernetes.slack.com/messages/openebs)
[![Community Meetings](https://img.shields.io/badge/Community-Meetings-blue)](https://github.com/openebs/community/blob/HEAD/README.md#community)
[![FOSSA Status](https://app.fossa.com/api/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils.svg?type=shield&issueType=license)](https://app.fossa.com/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils?ref=badge_shield&issueType=license)

This repository contains the scripts required for building the linux-utils image used for launching OpenEBS helper jobs. It is based on UBI micro, and on Alpine for arm/v7, which UBI does not support.
This repository also acts as a trigger to initiate the release workflow. For example:  

- Creating a release tag from `develop` branch with a release tag like v3.m.n, will result in tagging the downstream repos with the tag v3.m.n on branch v3.m.x
- Creating a release tag from `v2.12.x` branch with a release tag like v2.12.1, will result in tagging the downstream repos with tag v2.12.1 on branches v2.12.x

For more information on the release process, see [RELEASE.md](https://github.com/openebs/openebs/blob/HEAD/RELEASE.md)

## Shared GitHub Actions

### OpenShift preflight

[.github/actions/openshift-preflight](.github/actions/openshift-preflight/action.yml) runs OpenShift's preflight container certification checks on an image
reference, an OCI archive or a `docker-daemon:<image>`, and fails on any failed check other than the `allowed-failures`.
With `image-artifact`, it first downloads that artifact into `runner.temp`, e.g. the OCI archive from an earlier build job.

```yaml
- uses: openebs/linux-utils/.github/actions/openshift-preflight@develop
  with:
    image-artifact: image
    image: ${{ runner.temp }}/image.tar
    platforms: linux/amd64,linux/arm64
    allowed-failures: RunAsNonRoot
```

### FIPS check

[.github/actions/fips-check](.github/actions/fips-check/action.yml) checks that an image uses FIPS 140-3 validated crypto, with established FIPS tools only, run by [fips-check.sh](.github/actions/fips-check/fips-check.sh), and fails on any failed check:

- **OpenShift FIPS scan:** Red Hat's FIPS scanner for OpenShift, [openshift/check-payload](https://github.com/openshift/check-payload)
  (packaged as `openshift-fips-scan`), checks every executable uses a certified module: the system OpenSSL FIPS provider,
  or an embedded one such as the Go Cryptographic Module. It relies on RHEL's rpm database, so the image must be
  RHEL-based (e.g. UBI).
- **OpenSSL:** Chainguard's [openssl-fips-test](https://github.com/chainguard-sandbox/openssl-fips-test) checks, through
  libcrypto, that the FIPS provider is available, used by default, and blocks non-approved algorithms. The image must ship
  it, at `openssl-fips-test` (default `/usr/local/bin/openssl-fips-test`), built against the same base as its OpenSSL, as
  it loads the image's libcrypto.
  It only reports CMVP certificates for the FIPS providers it knows, so
  [openssl-fips-test-rhel.patch](.github/actions/fips-check/openssl-fips-test-rhel.patch), for its commit `fd36cce`,
  adds RHEL 9's validated provider (`3.0.7-395c1a240fbfffd8`, CMVP #5573), for images to apply when building it.
- **Go:** the Go build info of each of the `go-binaries` records a Go Cryptographic Module (`GOFIPS140`) of at least
  `go-fips-min-module`, by default `v1.0.0`, the first CMVP-validated one, as for the OpenShift FIPS scan.

```yaml
- uses: openebs/linux-utils/.github/actions/fips-check@develop
  with:
    image-artifact: image
    image: ${{ runner.temp }}/image.tar
    go-binaries: /usr/local/bin/driver
```

Locally, `nix-shell nix/fips-check.nix` provides `fips-check.sh`, configured with the matching `FIPS_CHECK_*` env vars.

## License Compliance
[![FOSSA Status](https://app.fossa.com/api/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils.svg?type=large&issueType=license)](https://app.fossa.com/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils?ref=badge_large&issueType=license)
