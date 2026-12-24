# Filesystem and quota tools for OpenEBS helper jobs, on ubi-micro.

# Pinned by manifest list digest, since Red Hat rebuilds ubi9 tags in place.
FROM registry.access.redhat.com/ubi9/ubi-micro:9.9-1797409667@sha256:1e9b608b3cc00106edbb51b396c9cc4abd7f390b1bec3dbff769afd14ec12d03 AS micro

# ubi-micro has no package manager: install into a copy of it from ubi.
FROM registry.access.redhat.com/ubi9/ubi:9.9-1798025677@sha256:2d21cd0f4df65ece0483d3c4469887d09070077ebef20efb9f3da67016718096 AS build
COPY --from=micro / /rootfs
COPY dockerfiles/fs-utils/almalinux.repo /etc/yum.repos.d/

RUN dnf -y -q --installroot /rootfs --setopt reposdir=/etc/yum.repos.d \
      --setopt install_weak_deps=0 --nodocs install \
      util-linux xfsprogs e2fsprogs quota openssl-fips-provider \
 && rpm --root /rootfs -e --nodeps --noscripts systemd systemd-pam systemd-rpm-macros \
      dbus dbus-broker dbus-common pam libpwquality cracklib cracklib-dicts \
      shadow-utils libsemanage libdb \
 && rm -f /rootfs/usr/bin/login /rootfs/usr/bin/su /rootfs/usr/sbin/runuser \
 && dnf -q --installroot /rootfs clean all

# quotacheck and setquota link libcrypto: load only the FIPS provider.
RUN sed -i -e 's/^default = default_sect$/fips = fips_sect\nbase = base_sect/' \
      -e 's/^\[default_sect\]$/[fips_sect]\nactivate = 1\n\n[base_sect]/' \
      -e 's/^\[ evp_properties \]$/&\ndefault_properties = fips=yes/' \
      /rootfs/etc/pki/tls/openssl.cnf

# Only what differs from ubi-micro, or preflight fails HasModifiedFiles.
RUN --mount=from=micro,target=/micro dnf -y -q --setopt install_weak_deps=0 install rsync \
 && rsync -aH --checksum --compare-dest=/micro/ /rootfs/ /delta/

FROM micro
COPY --from=build /delta /
ENV OPENSSL_FORCE_FIPS_MODE=1

ARG DBUILD_DATE
ARG DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
ARG DBUILD_SITE_URL="https://www.openebs.io/"
ARG RELEASE_TAG

COPY LICENSE /licenses/LICENSE

# Runs as root: the helper pods chown host directories and set project quotas.

# version and release are overridden: inherited, they read ubi-micro's.
LABEL name="openebs/fs-utils" \
      vendor="OpenEBS" \
      maintainer="OpenEBS Maintainers" \
      version="${RELEASE_TAG:-develop}" \
      release="${DBUILD_DATE:-develop}" \
      summary="Filesystem and quota tools for OpenEBS helper jobs" \
      description="Provides the util-linux, XFS, ext2/3/4 and quota utilities used by OpenEBS helper jobs." \
      url="${DBUILD_SITE_URL}" \
      build-date="${DBUILD_DATE}" \
      io.k8s.display-name="OpenEBS Filesystem Utils" \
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
