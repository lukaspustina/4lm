#!/usr/bin/env bats
#
# C9: hf_is_cached returns exactly 1 when the snapshot-check `find` prints a
# path but exits 1 (a failing find must not read as "snapshot populated").

bats_require_minimum_version 1.5.0
load helpers/setup

setup() {
  export HF_HOME="${BATS_TMPDIR}/hf-${BATS_TEST_NAME}"
  rm -rf "${HF_HOME}"
  local base="${HF_HOME}/hub/models--mlx-community--test-repo"
  mkdir -p "${base}/refs" "${base}/blobs" "${base}/snapshots/abc123def456"
  printf '%s' abc123def456 >"${base}/refs/main"
  printf 'x' >"${base}/blobs/blob1"
  ln -s ../../blobs/blob1 "${base}/snapshots/abc123def456/model.safetensors"

  # Stub find: fails with output for the snapshot check, silent success otherwise.
  STUB_DIR="${BATS_TMPDIR}/c9-stub-${BATS_TEST_NAME}"
  rm -rf "${STUB_DIR}"
  mkdir -p "${STUB_DIR}"
  cat >"${STUB_DIR}/find" <<'EOF'
#!/bin/bash
case "$1" in
  */snapshots/*) echo "$1/model.safetensors"; exit 1 ;;
  *) exit 0 ;;
esac
EOF
  chmod +x "${STUB_DIR}/find"
}

@test "hf_is_cached: find printing a path and exiting 1 returns exactly 1" {
  run bash -c "
    export HOME='${HOME}'
    export HF_HOME='${HF_HOME}'
    source '${REPO_ROOT}/bin/4lm'
    PATH='${STUB_DIR}':\"\$PATH\"
    hf_is_cached 'mlx-community/test-repo'
  "
  [ "$status" -eq 1 ]
}
