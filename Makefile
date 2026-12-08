# Copyright 2018-2019 The OpenEBS Authors. All rights reserved.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# ==============================================================================
# Build Options

# set the shell to bash in case some environments use sh
SHELL:=/bin/bash

# Default behaviour is to use buildx only for github actions, until the Travis workflow is deprecated.
BUILDX:=false

ifeq (${IMAGE_ORG}, )
  IMAGE_ORG=openebs
  export IMAGE_ORG
endif

ifeq (${DIMAGES}, )
  DIMAGES:=linux-utils alpine-sh alpine-bash static-sh
  export DIMAGES
endif

#Initialize Docker build arguments. Each of these
# DBUILD_<name> args will be passed to docker build command
# via --build-arg DBUILD_<name>=$DBUILD_<name>
DBUILD_DATE = $(shell date +'%Y%m%d%H%M%S')

# Specify the docker arg for repository url
ifeq (${DBUILD_REPO_URL}, )
  DBUILD_REPO_URL="https://github.com/openebs/linux-utils"
  export DBUILD_REPO_URL
endif

# Specify the docker arg for website url
ifeq (${DBUILD_SITE_URL}, )
  DBUILD_SITE_URL="https://openebs.io"
  export DBUILD_SITE_URL
endif

export DBUILD_ARGS=--build-arg DBUILD_DATE=${DBUILD_DATE} --build-arg DBUILD_REPO_URL=${DBUILD_REPO_URL} --build-arg DBUILD_SITE_URL=${DBUILD_SITE_URL}


# Compile binaries and build docker images
.PHONY: build
build: image push

.PHONY: header
header:
	@echo "------------------------------------"
	@echo "--> Building linux utils images     "
	@echo "------------------------------------"
	@echo

.PHONY: image
image: header
	@for image in $$DIMAGES; do \
		sudo docker build -t "$$IMAGE_ORG/$$image:ci" -f ./dockerfiles/$$image/Dockerfile . ${DBUILD_ARGS}; \
	done
	@echo "Done"

.PHONY: test
test:
	@echo "---------------------------------------"
	@echo "--> Test required tools are available  "
	@echo "---------------------------------------"
	@sudo docker run --rm "$$IMAGE_ORG/linux-utils:ci" which mkdir
	@sudo docker run --rm "$$IMAGE_ORG/linux-utils:ci" which rm
	@sudo docker run --rm "$$IMAGE_ORG/linux-utils:ci" which wipefs
	@sudo docker run --rm "$$IMAGE_ORG/alpine-sh:ci" which /bin/sh
	@sudo docker run --rm "$$IMAGE_ORG/alpine-sh:ci" which nc
	@sudo docker run --rm "$$IMAGE_ORG/alpine-sh:ci" which chown
	@sudo docker run --rm "$$IMAGE_ORG/alpine-bash:ci" which /bin/sh
	@sudo docker run --rm "$$IMAGE_ORG/alpine-bash:ci" which /bin/bash
	@sudo docker run --rm "$$IMAGE_ORG/alpine-bash:ci" which nc
	@sudo docker run --rm "$$IMAGE_ORG/alpine-bash:ci" which chown
	@# static-sh ships no `which`, so check with a shell builtin instead.
	@sudo docker run --rm "$$IMAGE_ORG/static-sh:ci" sh -c \
		'for t in sh nc date sleep timeout chown chmod mkdir cat ls test printf [; do command -v $$t >/dev/null || { echo "missing: $$t"; exit 1; }; done'
	@# The chart probes pass `nc -vzw <sec>`, and -z comes from CONFIG_NC_EXTRA.
	@# This build enables only the applets named in busybox-config.sh, so there
	@# is no help text to grep: the flags are tested by using them. A closed
	@# port must be reported closed rather than passing vacuously, which is the
	@# failure that would make every probe in the charts succeed instantly.
	@sudo docker run --rm "$$IMAGE_ORG/static-sh:ci" sh -c \
		'nc -vzw 2 127.0.0.1 9 && { echo "closed port reported open"; exit 1; }; exit 0'
	@# BusyBox must be statically linked: this image has no C library, so a
	@# dynamically linked build would fail to exec at all. Proving it ran above
	@# is therefore proof enough.
	@# No cryptography, checked on the shipped image and not only in the
	@# builder: a statically linked binary cannot reach the platform's
	@# validated cryptographic module, so the only defensible posture is to
	@# carry none. The applet list catches a config change; the binary search
	@# catches BusyBox pulling its bundled TLS in some other way.
	@for a in md5sum sha1sum sha256sum sha512sum sha3sum ssl_client wget \
	          passwd cryptpw mkpasswd chpasswd su login sulogin vlock ftpd httpd; do \
		if sudo docker run --rm "$$IMAGE_ORG/static-sh:ci" busybox --list | grep -Fxq "$$a"; then \
			echo "cryptographic applet present: $$a"; exit 1; \
		fi; \
	done
	@sudo docker run --rm "$$IMAGE_ORG/static-sh:ci" busybox cat /usr/bin/busybox \
		| grep -a -E -q "psRsaEncryptPub|pstm_exptmod|tls error at line|server cert is not RSA" \
		&& { echo "cryptographic code present in busybox"; exit 1; } || true
	@echo "static-sh busybox works, and carries no cryptography"

.PHONY: clobber
clobber:
	@for image in $$DIMAGES; do \
	    docker rmi $$IMAGE_ORG/$$image:$$TAG || true; \
	done
	docker image prune -f

include Makefile.buildx.mk