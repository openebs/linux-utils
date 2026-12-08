# Minimal shell image for OpenEBS helper and init containers, on Red Hat's
# hi/static base, carrying no cryptography.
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
# FIPS: this image contains no cryptography, and that is enforced rather than
# asserted. A statically linked binary cannot reach the platform's validated
# cryptographic module - there is no dynamic linking by which to load one - so
# the only coherent posture for an image built this way is to perform no
# cryptography at all. BusyBox is therefore built from source with a config
# that never enables a digest, TLS or crypt(3) applet, and the build fails if
# any of them, or the TLS code BusyBox bundles, ends up in the binary. Nothing
# here reads /proc/sys/crypto/fips_enabled, because nothing here would change
# behaviour if it did; the probes speak plain TCP, never TLS.
#
# Distribution BusyBox packages do not meet that bar. Alpine's busybox-static,
# which an earlier revision of this image used, ships md5sum, sha1sum,
# sha256sum, sha512sum, sha3sum, cryptpw, passwd, chpasswd, ssl_client and a
# complete MatrixSSL-derived TLS client (psRsaEncryptPub, pstm_exptmod) - all
# unused by the probes, all reachable as `busybox <applet>`.
#
# The cost of building from source is that there is no package metadata for a
# scanner to read, so trivy cannot identify the BusyBox version from the image
# the way it could with an apk. The version is pinned in BUSYBOX_VERSION below
# and recorded in the io.openebs.busybox-version label; bump both together and
# re-pin BUSYBOX_SHA256 when BusyBox publishes a fix. The applet list is small
# enough that most BusyBox advisories do not reach this image at all.
#
# Size, measured uncompressed with `docker image inspect --format '{{.Size}}'`:
# alpine-sh 8.02 MiB, this image 13.79 MiB, a ubi-micro+bash equivalent
# 21.95 MiB. Roughly 10 MiB of hi/static is its rpm database, which is kept:
# it is what lets a scanner enumerate the base packages.
#
# hi/static publishes linux/amd64, linux/arm64 and linux/s390x. It publishes
# no linux/ppc64le, so this image is built for three platforms where the
# alpine images here are built for four. alpine-sh remains for ppc64le.

ARG BUSYBOX_VERSION=1.37.0
# sha256 of busybox-${BUSYBOX_VERSION}.tar.bz2, as published at
# https://busybox.net/downloads/busybox-1.37.0.tar.bz2.sha256
ARG BUSYBOX_SHA256=3311dff32e746499f4df0d5df04d7eb396382d7e108bb9250e7b519b837043a4

FROM alpine:3.23.5 AS busybox
ARG BUSYBOX_VERSION
ARG BUSYBOX_SHA256

# linux-headers is not optional: BusyBox includes linux/capability.h and
# friends, and without it the build fails part way through libbb.
RUN apk add --no-cache build-base perl bzip2 curl linux-headers

WORKDIR /build
RUN curl -fsSLO "https://busybox.net/downloads/busybox-${BUSYBOX_VERSION}.tar.bz2" && \
    echo "${BUSYBOX_SHA256}  busybox-${BUSYBOX_VERSION}.tar.bz2" | sha256sum -c - && \
    tar -xjf "busybox-${BUSYBOX_VERSION}.tar.bz2"

WORKDIR /build/busybox-${BUSYBOX_VERSION}
COPY dockerfiles/static-sh/busybox-config.sh /busybox-config.sh
RUN sh /busybox-config.sh

# Redirected rather than piped: `make | tail` reports the exit status of tail,
# so a failed build looks like a successful one and only shows up later as a
# missing binary.
RUN make -j"$(nproc)" > /build/make.log 2>&1 || { tail -40 /build/make.log; exit 1; }

# The FIPS claim above, checked against the artefact rather than the config.
# The applet list catches a config change; the string search catches BusyBox
# compiling its bundled TLS in for some other reason.
RUN set -eu; \
    for a in md5sum sha1sum sha256sum sha512sum sha3sum ssl_client wget \
             passwd cryptpw mkpasswd chpasswd su login sulogin vlock ftpd httpd; do \
        if ./busybox --list | grep -Fxq "$a"; then \
            echo "cryptographic applet present in binary: $a"; exit 1; \
        fi; \
    done; \
    for s in psRsaEncryptPub pstm_exptmod "tls error at line" "server cert is not RSA"; do \
        if grep -a -q "$s" busybox; then \
            echo "cryptographic code present in binary: $s"; exit 1; \
        fi; \
    done; \
    echo "no cryptographic applet or TLS code in the binary"

RUN mkdir -p /rootfs/usr/bin && \
    cp busybox /rootfs/usr/bin/busybox && \
    for applet in $(./busybox --list); do \
        ln -sf busybox "/rootfs/usr/bin/$applet"; \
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
ARG BUSYBOX_VERSION

COPY --from=busybox /rootfs/ /

# BusyBox is GPL-2.0-only, so its licence text and a written source offer ship
# beside this repository's Apache-2.0 licence. hi/static provides no /licenses
# directory of its own.
COPY LICENSE /licenses/LICENSE
COPY dockerfiles/static-sh/licenses/ /licenses/busybox/

# hi/static sets USER 65532, and that is inherited deliberately: it is why this
# image satisfies a RunAsNonRoot policy without a securityContext. The chown
# and chmod applets are still shipped for helper jobs that need them, but such
# a job has to ask for uid 0 explicitly via the pod's securityContext - as
# non-root they will fail with EPERM, which is the correct behaviour.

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
      description="Provides a statically linked BusyBox sh, nc, timeout, sleep, date, chown and chmod for OpenEBS helper and init containers. Built with no cryptographic applet and no TLS support." \
      url="${DBUILD_SITE_URL}" \
      build-date="${DBUILD_DATE}" \
      io.k8s.display-name="OpenEBS Static Shell" \
      io.k8s.description="Provides a statically linked BusyBox sh, nc, timeout, sleep, date, chown and chmod for OpenEBS helper and init containers. Built with no cryptographic applet and no TLS support."

# Building BusyBox from source leaves no package metadata for a scanner to
# read, so the version it would otherwise have reported is recorded here.
LABEL io.openebs.busybox-version="${BUSYBOX_VERSION}"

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
