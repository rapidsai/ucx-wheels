# UCXX CI

UCXX is maintained in the UCX repository, under `bindings/ucxx`
([openucx/ucx#12364](https://github.com/openucx/ucx/pull/12364)), except for
`distributed-ucxx`, which stays in [rapidsai/ucxx](https://github.com/rapidsai/ucxx).
This directory holds no UCXX code: it runs the RAPIDS CI of

- `libucxx` and `ucxx` from the UCXX tree in openucx/ucx `master`, and
- `distributed-ucxx` from the rapidsai/ucxx release branch of the same UCXX version
  (`release/<major.minor>` of `VERSION`), against those `libucxx`/`ucxx` packages.

Nothing is published yet: the packages are only kept as artifacts of the run.

## Workflows

They follow the structure of the RAPIDS repositories:

- `.github/workflows/ucxx_build.yaml` builds the conda packages and wheels with the
  RAPIDS shared workflows, and `.github/workflows/ucxx_test.yaml` tests them. Like the
  `build.yaml` and `test.yaml` of RAPIDS repositories, they are dispatched with the inputs
  of the RAPIDS nightly pipeline (`branch`, `date`, `sha`, `build_type`), and
  `ucxx_test.yaml` takes the packages from the `ucxx_build.yaml` run of the same branch
  and SHA. Docs and devcontainers are not built (the UCX pipeline builds the docs and runs
  the UCXX style checks).
- `.github/workflows/ucxx_nightly.yaml` dispatches both every night, with the same date
  and the SHA of the branch tip, like the RAPIDS nightly pipeline does, and on demand
  (`workflow_dispatch`, optionally for a given date).
- `.github/workflows/pr.yaml` runs the same jobs (`ucxx-*`) on pull requests that change
  `ucxx/`, `pr.yaml` or the `ucxx_*.yaml` workflows, in its own run: the UCXX jobs use
  nothing else of this repository, e.g., they take `libucx` from PyPI, not from the
  wheels built here. Keep them in sync
  with `ucxx_build.yaml` and `ucxx_test.yaml`. The jobs call the RAPIDS shared workflows
  directly, so that GitHub shows each of them, e.g., `ucxx-wheel-tests-distributed-ucxx`,
  as a group of its matrix jobs.

The date selects the sources of all jobs: `ucxx_nightly.yaml` passes the same one to
both runs, and `pr.yaml` fixes it when its run starts (`ucxx-sources-date`), so the tests
run against the sources of the packages they test. In a run that builds the packages
(`ucxx_build.yaml`, `pr.yaml`), `ci/fetch_sources.sh` points the RAPIDS artifact helpers
at that run (`RAPIDS_BUILD_WORKFLOW_NAME`), as they'd otherwise look for a `build.yaml`
run.

To dispatch the runs by hand, use the branch tip, its SHA and the same date for both:

```bash
SHA=$(gh api repos/rapidsai/ucx-wheels/branches/main -q .commit.sha); DATE=$(date -u +%F)
gh workflow run ucxx_build.yaml -R rapidsai/ucx-wheels --ref main -f branch=main -f date="$DATE" -f sha="$SHA"
# once that run succeeded:
gh workflow run ucxx_test.yaml -R rapidsai/ucx-wheels --ref main -f branch=main -f date="$DATE" -f sha="$SHA"
```

## Scripts

The RAPIDS shared workflows run the scripts in `ci/` from the root of this repository:

- **`libucxx`/`ucxx`**: `build_cpp.sh`, `build_python.sh`, `build_wheel_libucxx.sh`,
  `build_wheel_ucxx.sh`, `test_cpp.sh`, `test_python.sh` and `test_wheel_ucxx.sh` fetch
  the UCX tree and run the script of the same name from its `bindings/ucxx/ci`, through
  `fetch_ucx_bindings.sh`.
- **`distributed-ucxx`**: `build_wheel_distributed_ucxx.sh`, `test_python_distributed.sh`
  and `test_wheel_distributed_ucxx.sh` fetch the rapidsai/ucxx release branch and run
  the script of the same name from its `ci`, through `fetch_ucxx_distributed.sh`. The
  conda package is built by `build_python.sh`, after the UCXX tree ones and into the same
  output directory, from `conda/recipes/distributed-ucxx`
  (`build_python_distributed.sh`). The packages of `ucxx` and `distributed-ucxx` thus
  share one artifact, under the name `build_python.sh` of the UCXX tree gives it
  (`conda_python` `ucxx`), like in rapidsai/ucxx, where one recipe builds both: the
  `test_python_distributed.sh` of the release branch finds `distributed-ucxx` there,
  unchanged. The recipe mirrors the `distributed-ucxx` output of `conda/recipes/ucxx` of
  the release branch, which can't be used: it is part of the recipe of `ucxx`, and pins
  `ucxx` to its own build. Keep the two in sync.

## Following the UCXX tree in openucx/ucx

`VERSION`, `RAPIDS_VERSION` and `RAPIDS_BRANCH` in this directory are the ones of the
UCXX tree in openucx/ucx, `bindings/ucxx`, that the CI targets (today: UCXX 0.53, RAPIDS
26.12, `release/26.12`): the UCXX workflows use the RAPIDS shared workflows and CI
images of that RAPIDS version, not those of `main`. Every job checks that the cloned
UCXX tree and release branch are at that version, and fails otherwise, naming both
versions. When the UCXX tree moves to a new version:

1. Run `ci/release/update-version.sh` from the root of the repository, with the new
   UCXX version (the one of `bindings/ucxx/VERSION` in openucx/ucx), and the run context
   matching `bindings/ucxx/RAPIDS_BRANCH` there:

   ```bash
   # Its RAPIDS version has a release branch (RAPIDS_BRANCH is release/<version>):
   ./ci/release/update-version.sh --run-context=release 0.54.00
   # Its RAPIDS version is in development on main (RAPIDS_BRANCH is main):
   ./ci/release/update-version.sh --run-context=main 0.54.00
   ```

   It updates the three files above, and the `rapidsai/shared-workflows` references of
   `ucxx_build.yaml`, `ucxx_test.yaml` and the `ucxx-*` jobs of `pr.yaml`, to that
   branch. The other jobs of this repository stay on `main`. `distributed-ucxx` then
   comes from the matching release branch of rapidsai/ucxx, which has to exist.
2. Compare `conda/recipes/distributed-ucxx` with the `distributed-ucxx` output of
   `conda/recipes/ucxx` of the new release branch.

## Sources

`ci/fetch_sources.sh` takes:

| Variable | Default | Meaning |
|---|---|---|
| `UCXX_UCX_REPOSITORY` | `https://github.com/openucx/ucx` | UCX repository |
| `UCXX_UCX_REF` | `master` | ref of it |
| `UCXX_UCX_SRC_DIR` | `${TMPDIR:-/tmp}/ucx-src` | its checkout |
| `UCXX_DISTRIBUTED_REPOSITORY` | `https://github.com/rapidsai/ucxx` | repository for `distributed-ucxx` |
| `UCXX_DISTRIBUTED_REF` | `release/<major.minor of VERSION>` | ref of it |
| `UCXX_DISTRIBUTED_SRC_DIR` | `${TMPDIR:-/tmp}/ucxx-distributed-src` | its checkout |
| `UCXX_SOURCES_DATE` | `RAPIDS_NIGHTLY_DATE` | `YYYY-MM-DD`: use the last commit of each ref before 00:00 UTC of that day, instead of its tip |

The repositories are cloned in full, and a checkout directory that already holds a git
checkout is used as is.

- **Same commits for builds and tests**: the jobs start hours apart. They all select the
  commits from one date (see [Workflows](#workflows)), so the tests run against what was
  built. Every job logs the commits it uses.
- **Versions**: `libucxx` and `ucxx` take theirs from `VERSION` of the UCXX tree, like
  in the UCX pipeline, as the UCX repository has UCX tags, not UCXX ones.
  `distributed-ucxx` takes its version from the tags of rapidsai/ucxx, as in rapidsai/ucxx.
  They don't identify a build: another reason nothing built here may be published as is.
