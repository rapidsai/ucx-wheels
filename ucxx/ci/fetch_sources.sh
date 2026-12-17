#!/bin/bash
# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: BSD-3-Clause

# Sourced by fetch_ucx_bindings.sh and fetch_ucxx_distributed.sh. This
# repository holds no UCXX code: the UCXX CI clones the UCXX tree in openucx/ucx
# (bindings/ucxx) for libucxx and ucxx, and the matching release branch of
# rapidsai/ucxx for distributed-ucxx. See ucxx/README.md.
#
# Env (all optional):
#   UCXX_UCX_REPOSITORY   UCX repository (default: openucx/ucx)
#   UCXX_UCX_REF          ref of it (default: master)
#   UCXX_UCX_SRC_DIR      UCX checkout (default: ${TMPDIR:-/tmp}/ucx-src)
#   UCXX_DISTRIBUTED_REPOSITORY  repository for distributed-ucxx
#                         (default: rapidsai/ucxx)
#   UCXX_DISTRIBUTED_REF  ref of it (default: release/<major.minor of VERSION>,
#                         the release of the UCXX tree in openucx/ucx)
#   UCXX_DISTRIBUTED_SRC_DIR  its checkout
#                         (default: ${TMPDIR:-/tmp}/ucxx-distributed-src)
#   UCXX_SOURCES_DATE     YYYY-MM-DD: use the last commit of each ref before
#                         00:00 UTC of that day instead of its tip (default:
#                         RAPIDS_NIGHTLY_DATE, the date the workflow passes to
#                         all its jobs)
# A checkout directory that already holds a git checkout is used as is.

# Sets variables for the scripts sourcing it.
# shellcheck disable=SC2034

set -euo pipefail

UCXX_UCX_REPOSITORY="${UCXX_UCX_REPOSITORY:-https://github.com/openucx/ucx}"
UCXX_UCX_REF="${UCXX_UCX_REF:-master}"
UCXX_UCX_SRC_DIR="${UCXX_UCX_SRC_DIR:-${TMPDIR:-/tmp}/ucx-src}"
# The jobs of a run start hours apart: the date makes them all use the same
# commits.
UCXX_SOURCES_DATE="${UCXX_SOURCES_DATE:-${RAPIDS_NIGHTLY_DATE:-}}"

# The UCXX CI directory of this repository, ucxx/. Its VERSION and
# RAPIDS_VERSION are the ones of the UCXX tree in openucx/ucx it targets:
# ci/release/update-version.sh updates them and the RAPIDS version of the
# workflows when that tree moves (see ucxx/README.md).
UCXX_CI_DIR="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/.." && pwd)"
UCXX_CI_VERSION="$(head -n 1 "${UCXX_CI_DIR}/VERSION")"
UCXX_CI_RAPIDS_VERSION="$(head -n 1 "${UCXX_CI_DIR}/RAPIDS_VERSION")"

UCXX_DISTRIBUTED_REPOSITORY="${UCXX_DISTRIBUTED_REPOSITORY:-https://github.com/rapidsai/ucxx}"
UCXX_DISTRIBUTED_REF="${UCXX_DISTRIBUTED_REF:-release/$(cut -d. -f1,2 <<< "${UCXX_CI_VERSION}")}"
UCXX_DISTRIBUTED_SRC_DIR="${UCXX_DISTRIBUTED_SRC_DIR:-${TMPDIR:-/tmp}/ucxx-distributed-src}"

if [[ -n "${UCXX_SOURCES_DATE}" && ! "${UCXX_SOURCES_DATE}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
  echo "ERROR: UCXX_SOURCES_DATE must be YYYY-MM-DD, got '${UCXX_SOURCES_DATE}'" >&2
  exit 1
fi

# fetch_source REPOSITORY REF DIR: clone REPOSITORY into DIR and check out REF,
# at its last commit before UCXX_SOURCES_DATE if set. REF can be any ref
# (branch, tag, pull/<N>/head).
fetch_source() {
  local repository=$1 ref=$2 dir=$3 commit=FETCH_HEAD attempt

  if [[ -d "${dir}/.git" ]]; then
    echo "Using the existing checkout at ${dir}"
  else
    if [[ -e "${dir}" ]]; then
      echo "ERROR: ${dir} exists and is not a git checkout" >&2
      return 1
    fi
    echo "Cloning ${repository} into ${dir}"
    for attempt in 1 2 3 4 5; do
      if git clone -q --no-checkout "${repository}" "${dir}" &&
          git -C "${dir}" fetch -q origin "${ref}"; then
        break
      fi
      rm -rf "${dir}"
      if [[ "${attempt}" == 5 ]]; then
        echo "ERROR: failed to fetch ${ref} from ${repository}" >&2
        return 1
      fi
      sleep $((attempt * 10))
    done
    if [[ -n "${UCXX_SOURCES_DATE}" ]]; then
      commit="$(git -C "${dir}" rev-list -1 --first-parent \
                  --before="${UCXX_SOURCES_DATE} 00:00:00 +0000" FETCH_HEAD)"
      if [[ -z "${commit}" ]]; then
        echo "ERROR: no commit of ${ref} in ${repository} before ${UCXX_SOURCES_DATE}" >&2
        return 1
      fi
    fi
    git -C "${dir}" -c advice.detachedHead=false checkout -q "${commit}"
  fi
  echo "Source: ${repository} ${ref}${UCXX_SOURCES_DATE:+ before ${UCXX_SOURCES_DATE}}: $(git -C "${dir}" log -1 --format='%H (%cI)')"
}

# _committed_file DIR FILE: first line of FILE in DIR as committed. The wheel
# builds overwrite VERSION in the checkout, which may be reused.
_committed_file() {
  git -C "$1" show "HEAD:./$2" 2> /dev/null | head -n 1
}

# _check_versions NAME DIR: whether VERSION and RAPIDS_VERSION of DIR are the
# ones ucxx/ targets.
_check_versions() {
  local name=$1 dir=$2 version rapids_version
  version="$(_committed_file "${dir}" VERSION)"
  rapids_version="$(_committed_file "${dir}" RAPIDS_VERSION)"
  if [[ "${version}" != "${UCXX_CI_VERSION}" ||
        "${rapids_version}" != "${UCXX_CI_RAPIDS_VERSION}" ]]; then
    echo "ERROR: ${name} is UCXX ${version} (RAPIDS ${rapids_version}), ucxx/ targets UCXX ${UCXX_CI_VERSION} (RAPIDS ${UCXX_CI_RAPIDS_VERSION})." >&2
    echo "ERROR: run ci/release/update-version.sh, see ucxx/README.md." >&2
    return 1
  fi
}

# Clones the UCX tree; sets UCXX_SRC_DIR (the UCXX tree in it) and
# UCXX_SRC_VERSION (its version).
fetch_ucx_tree() {
  fetch_source "${UCXX_UCX_REPOSITORY}" "${UCXX_UCX_REF}" "${UCXX_UCX_SRC_DIR}"
  UCXX_SRC_DIR="${UCXX_UCX_SRC_DIR}/bindings/ucxx"
  if [[ ! -f "${UCXX_SRC_DIR}/VERSION" ]]; then
    echo "ERROR: no UCXX tree at ${UCXX_SRC_DIR}" >&2
    return 1
  fi
  _check_versions "The UCXX tree in ${UCXX_UCX_REPOSITORY} ${UCXX_UCX_REF}" "${UCXX_SRC_DIR}"
  UCXX_SRC_VERSION="$(_committed_file "${UCXX_SRC_DIR}" VERSION)"
}

# Clones the rapidsai/ucxx release branch of distributed-ucxx; sets
# UCXX_DISTRIBUTED_DIR.
fetch_ucxx_distributed() {
  fetch_source "${UCXX_DISTRIBUTED_REPOSITORY}" "${UCXX_DISTRIBUTED_REF}" "${UCXX_DISTRIBUTED_SRC_DIR}"
  UCXX_DISTRIBUTED_DIR="${UCXX_DISTRIBUTED_SRC_DIR}"
  if [[ ! -d "${UCXX_DISTRIBUTED_DIR}/python/distributed-ucxx" ]]; then
    echo "ERROR: no python/distributed-ucxx in ${UCXX_DISTRIBUTED_DIR}" >&2
    return 1
  fi
  _check_versions "${UCXX_DISTRIBUTED_REPOSITORY} ${UCXX_DISTRIBUTED_REF}" "${UCXX_DISTRIBUTED_DIR}"
}

# Unless the workflow names the one that built the packages (ucxx_test.yaml
# names ucxx_build.yaml), the artifacts of earlier jobs are in this same
# workflow run (ucxx_build.yaml, pr.yaml). The RAPIDS artifact helpers would
# otherwise look for a build.yaml run for anything but pull requests.
if [[ -z "${RAPIDS_BUILD_WORKFLOW_NAME:-}" && "${GITHUB_WORKFLOW_REF:-}" =~ \.github/workflows/([^@/]+)@ ]]; then
  export RAPIDS_BUILD_WORKFLOW_NAME="${BASH_REMATCH[1]}"
fi

# Output directories are used after the scripts return, from the workspace:
# keep them valid across changes of directory.
for _ucxx_var in RAPIDS_CONDA_BLD_OUTPUT_DIR RAPIDS_WHEEL_BLD_OUTPUT_DIR RAPIDS_TESTS_DIR; do
  if [[ -n "${!_ucxx_var:-}" && "${!_ucxx_var}" != /* ]]; then
    export "${_ucxx_var}=${PWD}/${!_ucxx_var}"
  fi
done
unset _ucxx_var
