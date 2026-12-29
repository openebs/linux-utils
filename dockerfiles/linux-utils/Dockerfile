# Filesystem and quota tools for OpenEBS helper jobs, on ubi-micro (Alpine on arm/v7, which UBI doesn't support).

ARG TARGETARCH

FROM registry.access.redhat.com/ubi9/ubi-micro:9.9@sha256:1e9b608b3cc00106edbb51b396c9cc4abd7f390b1bec3dbff769afd14ec12d03 AS micro

# ubi-micro has no package manager: install into a copy of it from ubi.
FROM registry.access.redhat.com/ubi9/ubi:9.9@sha256:2d21cd0f4df65ece0483d3c4469887d09070077ebef20efb9f3da67016718096 AS build
COPY --from=micro / /rootfs
COPY dockerfiles/linux-utils/almalinux.repo /etc/yum.repos.d/

# The FIPS provider is the CMVP validated one (#5573): the UBI repos' metadata only lists the latest build, which isn't
# validated yet, but the validated packages are still on the UBI CDN (localpkg_gpgcheck checks their signature).
RUN arch=$(uname -m) \
 && fips=https://cdn-ubi.redhat.com/content/public/ubi/dist/ubi9/9/$arch/baseos/os/Packages/o \
 && dnf -y -q --installroot /rootfs --setopt reposdir=/etc/yum.repos.d \
      --setopt install_weak_deps=0 --setopt localpkg_gpgcheck=1 --nodocs install \
      util-linux xfsprogs e2fsprogs quota \
      $fips/openssl-fips-provider-3.0.7-8.el9.$arch.rpm $fips/openssl-fips-provider-so-3.0.7-8.el9.$arch.rpm \
 && rpm --root /rootfs -e --nodeps --noscripts systemd systemd-pam systemd-rpm-macros \
      dbus dbus-broker dbus-common pam libpwquality cracklib cracklib-dicts \
      shadow-utils libsemanage libdb \
 && rm -f /rootfs/usr/bin/login /rootfs/usr/bin/su /rootfs/usr/sbin/runuser \
 && dnf -q --installroot /rootfs clean all

# quotacheck and setquota link libcrypto. The OpenSSL config only loads the FIPS (+ base) provider; the stock
# config is kept as openssl-no-fips.cnf, for use via OPENSSL_CONF when FIPS mode is disabled.
RUN cp /rootfs/etc/pki/tls/openssl.cnf /rootfs/etc/pki/tls/openssl-no-fips.cnf \
 && sed -i -e 's/^default = default_sect$/fips = fips_sect\nbase = base_sect/' \
      -e 's/^\[default_sect\]$/[fips_sect]\nactivate = 1\n\n[base_sect]/' \
      -e 's/^\[ evp_properties \]$/&\ndefault_properties = fips=yes/' \
      /rootfs/etc/pki/tls/openssl.cnf

# Only what differs from ubi-micro, or preflight fails HasModifiedFiles.
RUN --mount=from=micro,target=/micro dnf -y -q --setopt install_weak_deps=0 install rsync \
 && rsync -aH --checksum --compare-dest=/micro/ /rootfs/ /delta/

FROM micro AS final-ubi
COPY --from=build /delta /

FROM alpine:3.23.5 AS final-arm
RUN apk add --no-cache util-linux xfsprogs xfsprogs-extra e2fsprogs-extra quota-tools

FROM final-ubi AS final-amd64
FROM final-ubi AS final-arm64
FROM final-ubi AS final-ppc64le

FROM final-${TARGETARCH}

ARG DBUILD_DATE
ARG DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
ARG DBUILD_SITE_URL="https://www.openebs.io/"
ARG RELEASE_TAG

COPY LICENSE /licenses/LICENSE

# Runs as root: the helper pods chown host directories and set project quotas.

# version and release are overridden: inherited, they read ubi-micro's.
LABEL name="openebs/linux-utils" \
      vendor="OpenEBS" \
      maintainer="OpenEBS Maintainers" \
      version="${RELEASE_TAG:-develop}" \
      release="${DBUILD_DATE:-develop}" \
      summary="Filesystem and quota tools for OpenEBS helper jobs" \
      description="Provides the util-linux, XFS, ext2/3/4 and quota utilities used by OpenEBS helper jobs." \
      url="${DBUILD_SITE_URL}" \
      build-date="${DBUILD_DATE}" \
      io.k8s.display-name="OpenEBS Linux Utils" \
      io.k8s.description="Provides the util-linux, XFS, ext2/3/4 and quota utilities used by OpenEBS helper jobs."

# Cleared: inherited, they name a commit in Red Hat's repo.
LABEL vcs-ref="" \
      vcs-type=""

LABEL org.label-schema.schema-version="1.0"
LABEL org.label-schema.name="linux-utils"
LABEL org.label-schema.description="Linux Container for OpenEBS Helper jobs"
LABEL org.label-schema.build-date=$DBUILD_DATE
LABEL org.label-schema.vcs-url=$DBUILD_REPO_URL
LABEL org.label-schema.url=$DBUILD_SITE_URL
