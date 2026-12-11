#!/usr/bin/env bats
#
# C8: an empty snapshot directory makes hf_is_cached return exactly 1
# (not a pipeline status, not 0, not another code).

bats_require_minimum_version 1.5.0
load helpers/setup

setup() {
  export HF_HOME="${BATS_TMPDIR}/hf-${BATS_TEST_NAME}"
  rm -rf "${HF_HOME}"
  mkdir -p "${HF_HOME}/hub"
}

@test "hf_is_cached: empty snapshot directory returns exactly 1" {
  local base="${HF_HOME}/hub/models--mlx-community--test-repo"
  mkdir -p "${base}/refs" "${base}/blobs" "${base}/snapshots/abc123def456"
  printf '%s' "abc123def456" >"${base}/refs/main"

  run bash -c "
    export HOME='${HOME}'
    export HF_HOME='${HF_HOME}'
    source '${REPO_ROOT}/bin/4lm'
    hf_is_cached 'mlx-community/test-repo'
  "
  [ "$status" -eq 1 ]
}
