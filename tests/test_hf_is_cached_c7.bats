#!/usr/bin/env bats
#
# C7: a snapshot directory holding exactly one file passes the hf_is_cached
# snapshot check (protects the SC2337 rewrite of the find | grep -q pipeline).

bats_require_minimum_version 1.5.0
load helpers/setup

setup() {
  export HF_HOME="${BATS_TMPDIR}/hf-${BATS_TEST_NAME}"
  rm -rf "${HF_HOME}"
  mkdir -p "${HF_HOME}/hub"
}

@test "hf_is_cached: snapshot dir with exactly one file passes" {
  local base="${HF_HOME}/hub/models--mlx-community--one-file"
  local sha="abc123def456"
  mkdir -p "${base}/refs" "${base}/blobs" "${base}/snapshots/${sha}"
  printf '%s' "${sha}" >"${base}/refs/main"
  printf 'x' >"${base}/blobs/blob1"
  ln -s ../../blobs/blob1 "${base}/snapshots/${sha}/model.safetensors"

  run bash -c "
    export HOME='${HOME}'
    export HF_HOME='${HF_HOME}'
    source '${REPO_ROOT}/bin/4lm'
    hf_is_cached 'mlx-community/one-file'
  "
  [ "$status" -eq 0 ]
}
