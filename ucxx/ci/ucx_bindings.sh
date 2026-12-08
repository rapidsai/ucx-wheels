#!/bin/bash
# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: BSD-3-Clause

# Sourced by the libucxx/ucxx CI entry points in this directory: clones the
# UCXX tree in openucx/ucx (bindings/ucxx) and changes into it, so that the
# entry points run the CI script of the same name from it. See ucxx/README.md
# and fetch_sources.sh.

set -euo pipefail

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/fetch_sources.sh"

fetch_ucx_tree

# rapids-generate-version derives the version from the tags of the repository
# it runs in, and the UCX repository carries UCX tags, not UCXX ones: report
# the VERSION of the UCXX tree instead, like the UCX pipeline does
# (buildlib/tools/build_ucxx.sh in openucx/ucx).
_ucxx_shim_dir="$(mktemp -d)"
cat > "${_ucxx_shim_dir}/rapids-generate-version" <<SHIM
#!/bin/bash
echo -n "${UCXX_SRC_VERSION}\${RAPIDS_VERSION_SUFFIX:-}"
SHIM
chmod +x "${_ucxx_shim_dir}/rapids-generate-version"
export PATH="${_ucxx_shim_dir}:${PATH}"
unset _ucxx_shim_dir

cd "${UCXX_SRC_DIR}"
