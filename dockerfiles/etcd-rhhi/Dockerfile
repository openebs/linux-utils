# syntax=docker/dockerfile:1.6
#
# OpenEBS etcd image on Red Hat Hardened Images (RHHI / Project Hummingbird),
# compatible with the Bitnami etcd Helm chart (keeps the /opt/bitnami scripts,
# env vars, /bitnami/etcd data path and UID 1001).
#
# etcd itself is Red Hat's build from hi/etcd; nothing is compiled here.
# All added packages come from the public Hummingbird repo, so the image stays
# under the UBI EULA; the com.redhat.license_terms and distribution-scope labels
# are inherited from the base image.
#
# Build:
#   docker build -f dockerfiles/etcd-rhhi/Dockerfile -t docker.io/openebs/openebs-etcd:3.6.13 .
#   docker buildx build --platform linux/amd64,linux/arm64 -t ... --push .

# Red Hat Hardened etcd, 3.6 stream (builder variant: has bash + dnf).
# The build workflow pins this tag to its current digest for each run.
ARG ETCD_BASE_IMAGE=registry.access.redhat.com/hi/etcd:3.6-builder
# Existing image the chart uses today; only its Bitnami shell scripts are reused.
ARG BITNAMI_SCRIPTS_IMAGE=docker.io/openebs/etcd:3.6.4-debian-12-r0@sha256:c86c06f1ce6a08b6df21eb7a9655b1818778b64c85b5cbb8413ebf7534789730

############################################################################
# Stage 1: Bitnami etcd scripts (Apache-2.0) taken from the image in use today
############################################################################
FROM --platform=$BUILDPLATFORM ${BITNAMI_SCRIPTS_IMAGE} AS scripts

############################################################################
# Stage 2: runtime image, built directly on the RHHI etcd image
# (not FROM scratch, so the image keeps the RHHI layers, labels and license terms.
# preflight's BasedOnUbi check still fails for RHHI-based images; the workflow allows it)
############################################################################
FROM ${ETCD_BASE_IMAGE}
ARG BITNAMI_SCRIPTS_IMAGE
# etcd version of the base image; passed in by the build workflow (etcd --version).
ARG ETCD_VERSION
ARG TARGETARCH
USER 0
RUN test -n "${ETCD_VERSION}" || { echo 'ETCD_VERSION build arg is required' >&2; exit 1; }

# Tools the Bitnami scripts call that the RHHI builder image lacks:
# ps (procps-ng), awk (gawk), hostname, yq. bash, sed, grep, find, getent are present.
RUN dnf -y --setopt=install_weak_deps=0 --setopt=tsflags=nodocs \
        install procps-ng gawk hostname yq \
 && dnf -y clean all \
 && rm -rf /var/cache/dnf /var/cache/libdnf5 /var/log/dnf* /var/lib/dnf

SHELL ["/bin/bash", "-o", "errexit", "-o", "nounset", "-o", "pipefail", "-c"]

# Only shell scripts and license text come from the Debian image, no Debian binaries.
COPY --from=scripts /opt/bitnami/scripts/  /opt/bitnami/scripts/
COPY --from=scripts /opt/bitnami/licenses/ /licenses/bitnami/

# Put Red Hat's etcd binaries and yq where the Bitnami scripts expect them.
RUN mkdir -p /opt/bitnami/etcd/bin /opt/bitnami/common/bin /licenses \
 && for b in etcd etcdctl etcdutl; do ln -s "/usr/bin/$b" "/opt/bitnami/etcd/bin/$b"; done \
 && ln -s "$(command -v yq)" /opt/bitnami/common/bin/yq \
 && printf '%s\n' \
      "etcd, etcdctl, etcdutl: Red Hat Hardened Images build (hi/etcd), Apache-2.0." \
      "OS packages: Project Hummingbird, see /usr/share/licenses and the *-source images." \
      "Bitnami etcd scripts: Apache-2.0, see /licenses/bitnami." \
      > /licenses/README \
 && chmod g+rwX /opt/bitnami \
 && /opt/bitnami/scripts/etcd/postunpack.sh \
 && chgrp -R 0 /opt/bitnami /bitnami \
 && chmod -R g=u /opt/bitnami /bitnami \
 && (find / -xdev -perm /6000 -type f -exec chmod a-s {} \; || true)

LABEL name="openebs-etcd" \
      vendor="OpenEBS" \
      maintainer="OpenEBS" \
      version="${ETCD_VERSION}" \
      release="1" \
      summary="etcd key-value store for OpenEBS Mayastor" \
      description="Red Hat Hardened Images etcd 3.6 with Bitnami etcd container scripts (from ${BITNAMI_SCRIPTS_IMAGE}) for use with the Bitnami etcd Helm chart." \
      io.k8s.display-name="etcd" \
      io.k8s.description="etcd key-value store for OpenEBS Mayastor" \
      io.openshift.tags="etcd,openebs,mayastor" \
      org.opencontainers.image.source="https://github.com/openebs/linux-utils"

ENV HOME="/" \
    OS_ARCH="${TARGETARCH}" \
    OS_FLAVOUR="rhhi" \
    OS_NAME="linux" \
    APP_VERSION="${ETCD_VERSION}" \
    BITNAMI_APP_NAME="etcd" \
    DISABLE_WELCOME_MESSAGE="yes" \
    IMAGE_REVISION="1" \
    PATH="/opt/bitnami/common/bin:/opt/bitnami/etcd/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

EXPOSE 2379 2380

WORKDIR /opt/bitnami/etcd
USER 1001
ENTRYPOINT [ "/opt/bitnami/scripts/etcd/entrypoint.sh" ]
CMD [ "/opt/bitnami/scripts/etcd/run.sh" ]
