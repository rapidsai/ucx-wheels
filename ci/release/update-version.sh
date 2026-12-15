#!/bin/bash
# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: BSD-3-Clause

###############################
# UCXX CI Version Updater     #
###############################

## Usage
# Primary interface: ./ci/release/update-version.sh --run-context=main|release <new_ucxx_version>
# Fallback: Environment variable support for automation needs
# NOTE: Must be run from the root of the repository
#
# Updates the UCXX version the UCXX CI targets (ucxx/, see ucxx/README.md): the
# version of the UCXX tree in openucx/ucx (bindings/ucxx/VERSION), and the
# RAPIDS version that goes with it. The version of the UCX wheels built here
# (UCX_WHEEL_VERSION.txt) is not affected.
#
# CLI args take precedence when both are provided
# If neither RUN_CONTEXT nor --run-context is provided, defaults to main
#
# Examples:
#   ./ci/release/update-version.sh --run-context=main 0.54.00
#   ./ci/release/update-version.sh --run-context=release 0.54.00
#   RAPIDS_RUN_CONTEXT=main ./ci/release/update-version.sh 0.54.00

set -euo pipefail

# Verify we're running from the repository root
if [[ ! -f "UCX_WHEEL_VERSION.txt" ]] || [[ ! -f "ucxx/VERSION" ]] || [[ ! -f "ci/release/update-version.sh" ]]; then
    echo "Error: This script must be run from the root of the ucx-wheels repository"
    echo ""
    echo "Usage:"
    echo "  cd /path/to/ucx-wheels"
    echo "  ./ci/release/update-version.sh --run-context=main|release <new_ucxx_version>"
    exit 1
fi

# Parse command line arguments
CLI_RUN_CONTEXT=""
POSITIONAL_ARGS=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --run-context=*)
      CLI_RUN_CONTEXT="${1#*=}"
      shift
      ;;
    *)
      POSITIONAL_ARGS+=("$1")
      shift
      ;;
  esac
done

# Format is Major.Minor.Patch - no leading 'v' or trailing 'a'
# Example: 0.54.00
NEXT_FULL_TAG="${POSITIONAL_ARGS[0]:-}"

# Determine RUN_CONTEXT with CLI precedence over environment variable, defaulting to main
if [[ -n "${CLI_RUN_CONTEXT}" ]]; then
    RUN_CONTEXT="${CLI_RUN_CONTEXT}"
    echo "Using run-context from CLI: ${RUN_CONTEXT}"
elif [[ -n "${RAPIDS_RUN_CONTEXT:-}" ]]; then
    RUN_CONTEXT="${RAPIDS_RUN_CONTEXT}"
    echo "Using run-context from environment: ${RUN_CONTEXT}"
else
    RUN_CONTEXT="main"
    echo "No run-context provided, defaulting to: ${RUN_CONTEXT}"
fi

# Validate RUN_CONTEXT value
if [[ "${RUN_CONTEXT}" != "main" && "${RUN_CONTEXT}" != "release" ]]; then
    echo "Error: Invalid run-context value '${RUN_CONTEXT}'"
    echo "Valid values: main, release"
    exit 1
fi

# Validate version argument
if [[ ! "${NEXT_FULL_TAG}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Error: A version argument like 0.54.00 is required, got '${NEXT_FULL_TAG}'"
    echo "Usage: ${0} --run-context=<context> <new_ucxx_version>"
    echo "   or: RAPIDS_RUN_CONTEXT=<context> ${0} <new_ucxx_version>"
    echo "Note: Defaults to main when run-context is not specified"
    exit 1
fi

# Get <major>.<minor> for next version
NEXT_MAJOR=$(echo "$NEXT_FULL_TAG" | awk '{split($0, a, "."); print a[1]}')
NEXT_MINOR=$(echo "$NEXT_FULL_TAG" | awk '{split($0, a, "."); print a[2]}')
NEXT_SHORT_TAG=${NEXT_MAJOR}.${NEXT_MINOR}

# Get RAPIDS version associated w/ ucx-py version, like rapidsai/ucxx does
NEXT_RAPIDS_SHORT_TAG="$(curl -sL "https://version.gpuci.io/ucx-py/${NEXT_SHORT_TAG}")"
if [[ ! "${NEXT_RAPIDS_SHORT_TAG}" =~ ^[0-9]{2}\.[0-9]{2}$ ]]; then
    echo "Error: no RAPIDS version found for UCXX ${NEXT_SHORT_TAG} (got '${NEXT_RAPIDS_SHORT_TAG}')"
    exit 1
fi
echo "Next UCXX version is ${NEXT_FULL_TAG}, with RAPIDS ${NEXT_RAPIDS_SHORT_TAG}"

# Set branch references based on RUN_CONTEXT
if [[ "${RUN_CONTEXT}" == "main" ]]; then
    RAPIDS_BRANCH_NAME="main"
    echo "Preparing development branch update => ${NEXT_FULL_TAG} (targeting main branch)"
elif [[ "${RUN_CONTEXT}" == "release" ]]; then
    RAPIDS_BRANCH_NAME="release/${NEXT_RAPIDS_SHORT_TAG}"
    echo "Preparing release branch update => ${NEXT_FULL_TAG} (targeting release/${NEXT_RAPIDS_SHORT_TAG} branch)"
fi

# Inplace sed replace; workaround for Linux and Mac
function sed_runner() {
    sed -i.bak ''"$1"'' "$2" && rm -f "${2}".bak
}

# Centralized version file update
echo "${NEXT_FULL_TAG}" > ucxx/VERSION
echo "${NEXT_RAPIDS_SHORT_TAG}.00" > ucxx/RAPIDS_VERSION
echo "${RAPIDS_BRANCH_NAME}" > ucxx/RAPIDS_BRANCH

# CI files - context-aware branch references of the UCXX workflows
for FILE in .github/workflows/ucxx_build.yaml .github/workflows/ucxx_test.yaml; do
  sed_runner "/shared-workflows/ s|@.*|@${RAPIDS_BRANCH_NAME}|g" "${FILE}"
done
# In pr.yaml, only the UCXX jobs (ucxx-*): the other jobs follow this repository.
awk -v ref="${RAPIDS_BRANCH_NAME}" '
  /^  [A-Za-z0-9_-]+:[[:space:]]*$/ { ucxx_job = ($1 ~ /^ucxx-/) }
  ucxx_job && /shared-workflows/ { sub(/@.*/, "@" ref) }
  { print }
' .github/workflows/pr.yaml > .github/workflows/pr.yaml.tmp
mv .github/workflows/pr.yaml.tmp .github/workflows/pr.yaml
