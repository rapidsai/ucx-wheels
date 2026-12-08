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
# Without the rapids-generate-version of the UCX tree (ucx_bindings.sh):
# distributed-ucxx takes its version from the tags of rapidsai/ucxx.
_ucxx_path="${PATH}"
source "${_ucxx_ci}/ucx_bindings.sh"
source "${UCXX_SRC_DIR}/ci/build_python.sh"
PATH="${_ucxx_path}" "${_ucxx_ci}/build_python_distributed.sh"
