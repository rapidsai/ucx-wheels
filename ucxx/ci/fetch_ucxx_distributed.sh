#!/bin/bash
# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: BSD-3-Clause

# Sourced by the distributed-ucxx CI entry points in this directory.
# distributed-ucxx is not part of the UCXX tree in openucx/ucx: it stays in
# rapidsai/ucxx. This clones the rapidsai/ucxx release branch matching that
# tree and changes into it, so that the entry points run the CI script of the
# same name from it, against the libucxx/ucxx packages built from the UCXX
# tree in openucx/ucx. See ucxx/README.md and fetch_sources.sh.

set -euo pipefail

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/fetch_sources.sh"

# The UCX tree only for its version (UCXX_SRC_VERSION), which the
# distributed-ucxx conda package depends on.
fetch_ucx_tree
fetch_ucxx_distributed

cd "${UCXX_DISTRIBUTED_DIR}"
