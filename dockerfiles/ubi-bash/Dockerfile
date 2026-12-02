# Minimal shell image for OpenEBS helper and init containers, on Red Hat UBI.
#
# ubi-micro already ships bash, coreutils-single (timeout, sleep, date, chown)
# and ncurses, which is everything the helper and probe commands use, so no
# package is installed here and the image needs no package manager.
#
# bash is the reason this is the micro image rather than a scratch one: its
# /dev/tcp redirection replaces netcat for the readiness probes, so nothing
# extra has to be installed to check that a dependency is listening.
# There is deliberately no FIPS configuration here. ubi-micro ships no crypto
# at all - no libcrypto, no libssl, no gnutls, no nss, no openssl binary - and
# the probes speak plain TCP, never TLS. Installing openssl-fips-provider would
# add a crypto stack, and its CVE surface, for code that nothing in this image
# calls. On a FIPS-enabled host the kernel is in FIPS mode regardless.
FROM registry.access.redhat.com/ubi9/ubi-micro:9.9

ARG DBUILD_DATE
ARG DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
ARG DBUILD_SITE_URL="https://www.openebs.io/"
ARG RELEASE_TAG

COPY LICENSE /licenses/LICENSE

# Red Hat's own labels describe ubi-micro, and an image that restates only some
# of them ends up making claims about itself that belong to the base: without
# the two below, `version` reads 9.9 and `release` is Red Hat's build id for
# every release of this image. RELEASE_TAG is the image tag the workflows build
# with, so the label and the tag always agree; the defaults are for a bare
# `docker build` that passes neither argument.
LABEL name="openebs/ubi-bash" \
      vendor="OpenEBS" \
      maintainer="OpenEBS Maintainers" \
      version="${RELEASE_TAG:-develop}" \
      release="${DBUILD_DATE:-develop}" \
      summary="Minimal shell container for OpenEBS helper jobs" \
      description="Provides bash, timeout, sleep, date and chown for OpenEBS helper and init containers." \
      url="${DBUILD_SITE_URL}" \
      build-date="${DBUILD_DATE}" \
      io.k8s.display-name="OpenEBS UBI Bash" \
      io.k8s.description="Provides bash, timeout, sleep, date and chown for OpenEBS helper and init containers."

# com.redhat.component, com.redhat.license_terms and cpe are left as inherited
# on purpose. They describe the base layer accurately, and cpe in particular is
# what vulnerability scanners read to select the Red Hat CVE feed, so clearing
# it would cost correct scan results.

LABEL org.label-schema.schema-version="1.0"
LABEL org.label-schema.name="linux-utils"
LABEL org.label-schema.description="Linux Container for OpenEBS Helper jobs"
LABEL org.label-schema.build-date=$DBUILD_DATE
LABEL org.label-schema.vcs-url=$DBUILD_REPO_URL
LABEL org.label-schema.url=$DBUILD_SITE_URL
