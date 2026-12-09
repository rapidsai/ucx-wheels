#!/bin/bash
# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: BSD-3-Clause

# Runs ci/build_python.sh of the UCXX tree in the UCX repository, then builds
# distributed-ucxx of the matching rapidsai/ucxx release branch into the same
# output directory, see ucxx/README.md. The workflow sources this script, so
# the UCXX one is sourced as well: the RAPIDS_PACKAGE_NAME it exports has to
# reach the workflow.

set -euo pipefail

_ucxx_ci="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
# Without the rapids-generate-version of the UCX tree (fetch_ucx_bindings.sh):
# distributed-ucxx takes its version from the tags of rapidsai/ucxx.
_ucxx_path="${PATH}"
source "${_ucxx_ci}/fetch_ucx_bindings.sh"
source "${UCXX_SRC_DIR}/ci/build_python.sh"

# The conda artifact name is set by the 'export RAPIDS_PACKAGE_NAME' of the
# build_python.sh of the UCXX tree, sourced above. The workflow sources this
# script, which makes that export visible to the CI runner: it uploads the
# whole output directory, with the packages of both the build_python.sh above
# and the build_python_distributed.sh below, as one artifact of that name. It
# is not set here, so that it stays the name the test scripts of the UCXX tree
# (test_python.sh) and of rapidsai/ucxx (test_python_distributed.sh) download.
: "${RAPIDS_PACKAGE_NAME:?the build_python.sh of the UCXX tree no longer sets RAPIDS_PACKAGE_NAME}"

# Into the same output directory, so the same artifact as the ucxx packages,
# where the test_python_distributed.sh of rapidsai/ucxx looks for it.
PATH="${_ucxx_path}" "${_ucxx_ci}/build_python_distributed.sh"
