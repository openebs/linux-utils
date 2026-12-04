# UBI counterpart of the linux-utils image. Additive: linux-utils keeps its
# alpine base and its linux/arm/v7 build, which UBI cannot offer.
#
# xfsprogs, e2fsprogs and quota are not in UBI's repositories; see
# almalinux.repo.
#
# quotacheck and setquota link libcrypto, so the image loads only the FIPS
# provider and forces FIPS mode.
#
# Both bases are pinned by digest because Red Hat rebuilds ubi9 tags in place.
# These are manifest-list digests -- a per-architecture digest fails every
# platform but amd64. Bump tag and digest together.
FROM registry.access.redhat.com/ubi9/ubi-micro:9.9-1794478307@sha256:dbd325b96bcd432dd42816d31412bdf1dc0fb973b79ed310344bc23c76c068db AS micro

# ubi-micro has no package manager, so install into a copy of it from the full
# ubi image and carry back only the result.
FROM registry.access.redhat.com/ubi9/ubi:9.9@sha256:7e9e550cff08de263c70e4808b5d93d3cc9efd371e23e5ef2700919896696609 AS build
COPY --from=micro / /rootfs
COPY dockerfiles/ubi-utils/almalinux.repo /etc/yum.repos.d/

# No lvm2: its only caller is node-disk-manager's cleanup job (pvs, dmsetup),
# which the OpenEBS chart does not ship. dmsetup is present anyway -- xfsprogs
# links libdevmapper.
RUN dnf -y -q --installroot /rootfs --setopt reposdir=/etc/yum.repos.d \
      --setopt install_weak_deps=0 --nodocs install \
      util-linux xfsprogs e2fsprogs quota openssl-fips-provider \
 && rpm --root /rootfs -e --nodeps --noscripts systemd systemd-pam systemd-rpm-macros \
      dbus dbus-broker dbus-common pam libpwquality cracklib cracklib-dicts \
      shadow-utils libsemanage libdb \
 && rm -f /rootfs/usr/bin/login /rootfs/usr/bin/su /rootfs/usr/sbin/runuser \
 && dnf -q --installroot /rootfs clean all

# Load only the FIPS (and base) provider, so non-FIPS algorithms cannot be
# fetched even explicitly.
RUN sed -i -e 's/^default = default_sect$/fips = fips_sect\nbase = base_sect/' \
      -e 's/^\[default_sect\]$/[fips_sect]\nactivate = 1\n\n[base_sect]/' \
      -e 's/^\[ evp_properties \]$/&\ndefault_properties = fips=yes/' \
      /rootfs/etc/pki/tls/openssl.cnf

# Carry forward only what differs from ubi-micro. Copying the whole rootfs
# rewrites the base's own files into a new layer, failing preflight
# HasModifiedFiles.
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

# version and release must be set explicitly, or they report ubi-micro's 9.9
# and Red Hat's build id.
LABEL name="openebs/ubi-utils" \
      vendor="OpenEBS" \
      maintainer="OpenEBS Maintainers" \
      version="${RELEASE_TAG:-develop}" \
      release="${DBUILD_DATE:-develop}" \
      summary="Filesystem and quota toolbox for OpenEBS helper jobs" \
      description="Provides the util-linux, XFS, ext2/3/4 and quota utilities used by OpenEBS helper jobs." \
      url="${DBUILD_SITE_URL}" \
      build-date="${DBUILD_DATE}" \
      io.k8s.display-name="OpenEBS UBI Utils" \
      io.k8s.description="Provides the util-linux, XFS, ext2/3/4 and quota utilities used by OpenEBS helper jobs."

# com.redhat.component, com.redhat.license_terms and cpe stay inherited: cpe is
# what scanners read to select the Red Hat CVE feed.

LABEL org.label-schema.schema-version="1.0"
LABEL org.label-schema.name="linux-utils"
LABEL org.label-schema.description="Linux Container for OpenEBS Helper jobs"
LABEL org.label-schema.build-date=$DBUILD_DATE
LABEL org.label-schema.vcs-url=$DBUILD_REPO_URL
LABEL org.label-schema.url=$DBUILD_SITE_URL
