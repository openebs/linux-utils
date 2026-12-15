# Minimal shell image for OpenEBS helper and init containers, on Red Hat's
# hi/static base.
#
# hi/static contains no executables at all - no shell, no package manager and
# no C library, only CA certificates, timezone data, /etc and an rpm database.
# Everything this image provides therefore arrives as one statically linked
# BusyBox, built against musl in the Alpine stage below and copied in.
#
# Why static rather than a base that already has a shell: the probe commands
# resolve service names (`nc -vzw 5 release-etcd 2379`), and a statically
# linked glibc binary cannot - getaddrinfo(3) wants libnss_dns.so at runtime,
# which an image with no C library will never have. musl resolves from
# /etc/resolv.conf itself with nothing else loaded, so name resolution works
# in an image that holds no shared library whatsoever.
#
# Why BusyBox rather than bash's /dev/tcp: bash cannot run here, and BusyBox
# brings `nc` back, so the chart probes stay the plain `nc -vzw` form every
# OpenEBS chart already uses instead of a bash-only redirection.
#
# Size, measured uncompressed with `docker image inspect --format '{{.Size}}'`:
# alpine-sh 8.02 MiB, this image 14.55 MiB, a ubi-micro+bash equivalent
# 21.95 MiB. Roughly 10 MiB of hi/static is its rpm database, which is kept:
# it is what lets a scanner enumerate the base packages.
#
# There is deliberately no FIPS configuration here. hi/static ships no crypto
# at all - no libcrypto, no libssl, no gnutls, no nss, no openssl binary - and
# the probes speak plain TCP, never TLS. BusyBox is built without TLS support.
# On a FIPS-enabled host the kernel is in FIPS mode regardless.
#
# hi/static publishes linux/amd64, linux/arm64 and linux/s390x. It publishes
# no linux/ppc64le, so this image is built for three platforms where the
# alpine images here are built for four. alpine-sh remains for ppc64le.

FROM alpine:3.23.5 AS busybox

# busybox-static is Alpine's BusyBox linked against musl with no shared
# libraries, including the NC_EXTRA applet options (-v, -z, -u, -n, -b, -o)
# that the probe commands pass. The Makefile `verify` target asserts both the
# applet list and those options, so an Alpine rebuild that drops either fails
# CI rather than shipping a probe that cannot run.
#
# The applet set is deliberately small: what the OpenEBS charts invoke in
# helper and init containers, plus enough to debug a stuck one by hand. Any
# applet can still be reached as `busybox <applet>` without a symlink.
RUN apk add --no-cache busybox-static && \
    mkdir -p /rootfs/usr/bin && \
    cp /bin/busybox.static /rootfs/usr/bin/busybox && \
    for applet in sh nc date sleep timeout chown chmod mkdir cat ls test printf; do \
        ln -s busybox "/rootfs/usr/bin/$applet"; \
    done

# Pinned by digest, unlike the alpine images in this repo. Alpine does not
# rebuild a patch tag, so alpine:3.23.5 is already immutable; Red Hat rebuilds
# hi/static in place and publishes only a `latest` stream alongside immutable
# build-id tags, so the bare tag names different content over time.
#
# The digest is the manifest list, covering all three platforms this image is
# built for. A per-architecture digest builds on amd64 and fails the other two
# at release time, which is the first place they are built.
#
# Bump both parts together when the scheduled trivy scan flags the base.
FROM registry.access.redhat.com/hi/static:1794255913@sha256:cac22d5a26d90c14801f8e48cc99dcb8a08f270cdc9ebaa205ac5b29f8a3d2fa

ARG DBUILD_DATE
ARG DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
ARG DBUILD_SITE_URL="https://www.openebs.io/"
ARG RELEASE_TAG

COPY --from=busybox /rootfs/ /

# BusyBox is GPL-2.0-only, so its licence text and a written source offer ship
# beside this repository's Apache-2.0 licence. hi/static provides no /licenses
# directory of its own.
COPY LICENSE /licenses/LICENSE
COPY dockerfiles/static-sh/licenses/ /licenses/busybox/

# Red Hat's own labels describe hi/static, and an image that restates only some
# of them ends up making claims about itself that belong to the base: without
# the two below, `version` reads `latest` and `release` is Red Hat's build id
# for every release of this image. RELEASE_TAG is the image tag the workflows
# build with, so the label and the tag always agree; the defaults are for a
# bare `docker build` that passes neither argument.
LABEL name="openebs/static-sh" \
      vendor="OpenEBS" \
      maintainer="OpenEBS Maintainers" \
      version="${RELEASE_TAG:-develop}" \
      release="${DBUILD_DATE:-develop}" \
      summary="Minimal static shell container for OpenEBS helper jobs" \
      description="Provides a statically linked BusyBox sh, nc, timeout, sleep, date and chown for OpenEBS helper and init containers." \
      url="${DBUILD_SITE_URL}" \
      build-date="${DBUILD_DATE}" \
      io.k8s.display-name="OpenEBS Static Shell" \
      io.k8s.description="Provides a statically linked BusyBox sh, nc, timeout, sleep, date and chown for OpenEBS helper and init containers."

# com.redhat.component, com.redhat.license_terms and cpe are left as inherited
# on purpose. They describe the base layer accurately, and cpe in particular is
# what vulnerability scanners read to select the Red Hat CVE feed, so clearing
# it would cost correct scan results.
#
# vcs-ref and vcs-type are different: hi/static sets them to a commit in Red
# Hat's own Hummingbird repository, which does not build this image. Inherited
# unchanged they would point a reader at the wrong source tree, so both are
# cleared and org.label-schema.vcs-url below names the repository that does.
LABEL vcs-ref="" \
      vcs-type=""

LABEL org.label-schema.schema-version="1.0"
LABEL org.label-schema.name="linux-utils"
LABEL org.label-schema.description="Linux Container for OpenEBS Helper jobs"
LABEL org.label-schema.build-date=$DBUILD_DATE
LABEL org.label-schema.vcs-url=$DBUILD_REPO_URL
LABEL org.label-schema.url=$DBUILD_SITE_URL
