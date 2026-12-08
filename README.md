# linux-utils

[![CI](https://github.com/openebs/linux-utils/actions/workflows/pull_request.yml/badge.svg)](https://github.com/openebs/linux-utils/actions/workflows/pull_request.yml)
[![Slack](https://img.shields.io/badge/chat-slack-ff1493.svg?style=flat-square)](https://kubernetes.slack.com/messages/openebs)
[![Community Meetings](https://img.shields.io/badge/Community-Meetings-blue)](https://github.com/openebs/community/blob/HEAD/README.md#community)
[![FOSSA Status](https://app.fossa.com/api/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils.svg?type=shield&issueType=license)](https://app.fossa.com/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils?ref=badge_shield&issueType=license)

This repository contains the scripts required for building a customized alpine based linux utils docker image used for launching OpenEBS helper jobs. 
This repository also acts as a trigger to initiate the release workflow. For example:  

- Creating a release tag from `develop` branch with a release tag like v3.m.n, will result in tagging the downstream repos with the tag v3.m.n on branch v3.m.x
- Creating a release tag from `v2.12.x` branch with a release tag like v2.12.1, will result in tagging the downstream repos with tag v2.12.1 on branches v2.12.x

For more information on the release process, see [RELEASE.md](https://github.com/openebs/openebs/blob/HEAD/RELEASE.md)

## Shared GitHub Actions

### OpenShift preflight

[.github/actions/openshift-preflight](.github/actions/openshift-preflight/action.yml) runs OpenShift's preflight container certification checks on an image
reference, an OCI archive or a `docker-daemon:<image>`, and fails on any failed check other than the `allowed-failures`.
With `image-artifact`, it first downloads that artifact into `runner.temp`, e.g. the OCI archive from an earlier build job.

```yaml
- uses: openebs/linux-utils/.github/actions/openshift-preflight@develop
  with:
    image-artifact: image
    image: ${{ runner.temp }}/image.tar
    platforms: linux/amd64,linux/arm64
    allowed-failures: RunAsNonRoot
```

## License Compliance
[![FOSSA Status](https://app.fossa.com/api/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils.svg?type=large&issueType=license)](https://app.fossa.com/projects/custom%2B162%2Fgithub.com%2Fopenebs%2Flinux-utils?ref=badge_large&issueType=license)
