#!/bin/bash
# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: BSD-3-Clause

# Runs ci/test_python_distributed.sh of the rapidsai/ucxx release branch
# against the libucxx/ucxx packages built from the UCXX tree in openucx/ucx,
# see ucxx/README.md.

set -euo pipefail

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/fetch_ucxx_distributed.sh"
# It takes distributed-ucxx from the conda_python artifact of ucxx, like in
# rapidsai/ucxx: build_python.sh builds both into that artifact. The artifacts
# come first among its channels, with strict channel priority, so the packages
# of rapidsai-nightly (the same versions, built by rapidsai/ucxx) are never
# candidates.
exec ./ci/test_python_distributed.sh "$@"
