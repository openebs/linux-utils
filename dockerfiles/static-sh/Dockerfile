# Minimal shell image for OpenEBS helper and init containers, carrying no
# cryptography.
#
# hi/static holds no executables at all - no shell, no package manager, no C
# library - so everything here is one statically linked BusyBox. It is linked
# against musl because a static glibc binary cannot resolve a service name:
# getaddrinfo(3) loads libnss_dns.so at runtime and there is nothing to load
# it from. musl reads /etc/resolv.conf itself.
#
# BusyBox is built from source rather than taken from a distribution package
# because the packaged builds ship digests, crypt(3) and a bundled TLS client.
# A static binary can never reach the platform's validated cryptographic
# module, so the only coherent FIPS posture is to carry no cryptography, and
# busybox-config.sh enables only the applets listed there. The verify step
# below fails the build if any crypto reaches the binary anyway.
#
# Building from source leaves no package metadata, so trivy cannot report the
# BusyBox version; it is pinned below and in the io.openebs.busybox-version
# label. Bump BUSYBOX_VERSION and BUSYBOX_SHA256 together.
#
# hi/static publishes no linux/ppc64le, so this image is built for three
# platforms where the alpine images here are built for four. alpine-sh
# remains for ppc64le.

ARG BUSYBOX_VERSION=1.37.0
# As published at https://busybox.net/downloads/busybox-1.37.0.tar.bz2.sha256
ARG BUSYBOX_SHA256=3311dff32e746499f4df0d5df04d7eb396382d7e108bb9250e7b519b837043a4

FROM alpine:3.23.5 AS busybox
ARG BUSYBOX_VERSION
ARG BUSYBOX_SHA256

# linux-headers is required: without it the build fails part way through libbb.
RUN apk add --no-cache build-base perl bzip2 curl linux-headers

WORKDIR /build
RUN curl -fsSLO "https://busybox.net/downloads/busybox-${BUSYBOX_VERSION}.tar.bz2" && \
    echo "${BUSYBOX_SHA256}  busybox-${BUSYBOX_VERSION}.tar.bz2" | sha256sum -c - && \
    tar -xjf "busybox-${BUSYBOX_VERSION}.tar.bz2"

WORKDIR /build/busybox-${BUSYBOX_VERSION}
COPY dockerfiles/static-sh/busybox-config.sh /busybox-config.sh
RUN sh /busybox-config.sh

# Redirected, not piped: `make | tail` reports tail's exit status, so a failed
# build looks successful and only surfaces later as a missing binary.
RUN make -j"$(nproc)" > /build/make.log 2>&1 || { tail -40 /build/make.log; exit 1; }

# The no-cryptography claim, checked against the artefact. The applet list
# catches a config change, the string search catches the bundled TLS arriving
# some other way.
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

# Pinned by digest: Red Hat rebuilds hi/static in place, so the tag names
# different content over time. The digest is the manifest list, covering all
# three platforms - a per-architecture digest builds on amd64 and fails the
# other two at release time. Bump both parts when trivy flags the base.
FROM registry.access.redhat.com/hi/static:1794255913@sha256:cac22d5a26d90c14801f8e48cc99dcb8a08f270cdc9ebaa205ac5b29f8a3d2fa

ARG DBUILD_DATE
ARG DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
ARG DBUILD_SITE_URL="https://www.openebs.io/"
ARG RELEASE_TAG
ARG BUSYBOX_VERSION

COPY --from=busybox /rootfs/ /

# hi/static provides no /licenses of its own, so the image carries this
# repository's Apache-2.0. BusyBox, built from source in the stage above, is
# GPL-2.0-only; its licence text is not shipped in the image.
COPY LICENSE /licenses/LICENSE

# USER 65532 is inherited from hi/static on purpose: it is why this image
# satisfies RunAsNonRoot without a securityContext. chown and chmod are still
# shipped, but a job needing them has to ask for uid 0 explicitly.

# Without the two overrides below, `version` reads `latest` and `release` is
# Red Hat's build id for every release of this image.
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

# Stands in for the package metadata a from-source build does not leave.
LABEL io.openebs.busybox-version="${BUSYBOX_VERSION}"

# com.redhat.component, com.redhat.license_terms and cpe stay inherited: they
# describe the base accurately, and cpe selects the Red Hat CVE feed. vcs-ref
# and vcs-type do not - they name a commit in Red Hat's Hummingbird repo,
# which does not build this image - so they are cleared.
LABEL vcs-ref="" \
      vcs-type=""

LABEL org.label-schema.schema-version="1.0"
LABEL org.label-schema.name="linux-utils"
LABEL org.label-schema.description="Linux Container for OpenEBS Helper jobs"
LABEL org.label-schema.build-date=$DBUILD_DATE
LABEL org.label-schema.vcs-url=$DBUILD_REPO_URL
LABEL org.label-schema.url=$DBUILD_SITE_URL
