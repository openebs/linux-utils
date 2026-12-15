# Minimal shell image for OpenEBS helper and init containers.
#
# hi/static holds no executables at all, so everything here is one statically
# linked BusyBox, built from source with no cryptographic applet. musl, not
# glibc: a static glibc binary cannot resolve a service name.

ARG BUSYBOX_VERSION=1.37.0
# As published at https://busybox.net/downloads/busybox-1.37.0.tar.bz2.sha256
ARG BUSYBOX_SHA256=3311dff32e746499f4df0d5df04d7eb396382d7e108bb9250e7b519b837043a4

FROM alpine:3.23.5 AS busybox
ARG BUSYBOX_VERSION
ARG BUSYBOX_SHA256

# linux-headers: without it the build fails part way through libbb.
RUN apk add --no-cache build-base perl bzip2 curl linux-headers

WORKDIR /build
RUN curl -fsSLO "https://busybox.net/downloads/busybox-${BUSYBOX_VERSION}.tar.bz2" && \
    echo "${BUSYBOX_SHA256}  busybox-${BUSYBOX_VERSION}.tar.bz2" | sha256sum -c - && \
    tar -xjf "busybox-${BUSYBOX_VERSION}.tar.bz2"

WORKDIR /build/busybox-${BUSYBOX_VERSION}
COPY dockerfiles/static-sh/busybox-config.sh /busybox-config.sh
RUN sh /busybox-config.sh

# Redirected, not piped: `make | tail` would report tail's exit status.
RUN make -j"$(nproc)" > /build/make.log 2>&1 || { tail -40 /build/make.log; exit 1; }

# The no-cryptography claim, checked against the binary.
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

# Pinned by digest, since Red Hat rebuilds hi/static in place. Must be the
# manifest list digest, not a per-architecture one.
FROM registry.access.redhat.com/hi/static:1794255913@sha256:cac22d5a26d90c14801f8e48cc99dcb8a08f270cdc9ebaa205ac5b29f8a3d2fa

ARG DBUILD_DATE
ARG DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
ARG DBUILD_SITE_URL="https://www.openebs.io/"
ARG RELEASE_TAG
ARG BUSYBOX_VERSION

COPY --from=busybox /rootfs/ /

# hi/static ships no /licenses of its own.
COPY LICENSE /licenses/LICENSE

# USER 65532 is inherited from hi/static on purpose: it satisfies RunAsNonRoot
# without a securityContext. A job needing chown must ask for uid 0 itself.

# version and release are overridden: inherited, they read `latest` and
# Red Hat's build id.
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

# Cleared: inherited, they name a commit in Red Hat's Hummingbird repo.
LABEL vcs-ref="" \
      vcs-type=""

LABEL org.label-schema.schema-version="1.0"
LABEL org.label-schema.name="linux-utils"
LABEL org.label-schema.description="Linux Container for OpenEBS Helper jobs"
LABEL org.label-schema.build-date=$DBUILD_DATE
LABEL org.label-schema.vcs-url=$DBUILD_REPO_URL
LABEL org.label-schema.url=$DBUILD_SITE_URL
