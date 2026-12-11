#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

load helpers/setup

# C13: _doctor_check_models_cached matches the profile's model path against
# `ollama list` output (ollama backend).

setup() {
  mkdir -p "${HOME}/.4lm/config/profiles" "${HOME}/stub"
  cp "${REPO_ROOT}/config/profiles/ollama.yaml" "${HOME}/.4lm/config/profiles/ollama.yaml"
  ln -sfn "${HOME}/.4lm/config/profiles/ollama.yaml" "${HOME}/.4lm/config/active-profile"
}

_stub_ollama_list() {
  cat > "${HOME}/stub/ollama" <<STUB
#!/usr/bin/env bash
printf '%s\n' "NAME ID SIZE MODIFIED" "$1"
STUB
  chmod +x "${HOME}/stub/ollama"
}

_run_check() {
  run bash -c "export PATH='${HOME}/stub':\"\${PATH}\"; source '${REPO_ROOT}/bin/4lm'; ACTIVE_CONFIG='${HOME}/.4lm/config/active-profile'; _doctor_check_models_cached"
}

@test "C13: ollama list holding the model path reports it cached" {
  _stub_ollama_list "qwen3-coder-next:q4_K_M  abc123  18 GB  2 days ago"
  _run_check
  [[ "$output" == *"model cached: qwen3-coder-next:q4_K_M"* ]]
  [[ "$output" != *"model not cached"* ]]
}

@test "C13: ollama list without the model path reports it not cached" {
  _stub_ollama_list "other-model:latest  def456  4 GB  1 day ago"
  _run_check
  [[ "$output" == *"model not cached: qwen3-coder-next:q4_K_M"* ]]
  [[ "$output" != *"model cached:"* ]]
}
