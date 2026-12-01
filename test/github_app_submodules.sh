#!/bin/bash

set -e
source "$(dirname "$0")/helpers.sh"
source "$resource_dir/common.sh"

submodule_app_payload() {
  jq -n '{source: {
    uri: "https://github.example.com/org-a/parent.git",
    github_api_url: "https://main-api.example.com/rest",
    github_api_version: "2026-03-10",
    submodule_credentials: [
      {url: "https://github.example.com/org-b/child.git",
       github_app_id: "202", github_app_private_key: "mock-key-b", github_app_org: "org-b"},
      {url: "https://other.example.com/org-c/nested.git",
       github_app_id: "303", github_app_private_key: "mock-key-c", github_app_org: "org-c",
       github_api_version: "2022-11-28"}
    ]
  }}'
}

mock_submodule_apps() {
  create_github_app_jwt() { echo "jwt-$1"; }
  get_github_app_install_id() {
    case "$2" in
      jwt-202)
        test "$1" = https://github.example.com/api/v3 || return 1
        test "$6" = 2026-03-10 || return 1
        echo 202 ;;
      jwt-303)
        test "$1" = https://other.example.com/api/v3 || return 1
        test "$6" = 2022-11-28 || return 1
        echo 303 ;;
      *) return 1 ;;
    esac
  }
  get_github_app_access_token() { echo "token-$3"; }
}

credential_password() {
  printf 'protocol=https\nhost=%s\npath=%s\n\n' "$1" "$2" |
    GIT_TERMINAL_PROMPT=0 git credential fill | sed -n 's/^password=//p'
}

it_selects_submodule_apps_by_repository_and_host() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  mock_submodule_apps
  git config --global credential.https://github.example.com.helper \
    '!f() { echo username=x-access-token; echo password=token-parent; }; f'
  configure_credentials "$(submodule_app_payload)"
  test "$(credential_password github.example.com org-a/parent.git)" = token-parent
  test "$(credential_password github.example.com org-b/child.git)" = token-202
  test "$(credential_password github.example.com org-b/child)" = token-202
  test "$(credential_password github.example.com org-b/child.git-extra)" = token-parent
  test "$(credential_password other.example.com org-c/nested.git)" = token-303
  if credential_password other.example.com unrelated/repo.git > "$TMPDIR/output" 2>/dev/null; then
    return 1
  fi
  test ! -s "$TMPDIR/output"
  test ! -s "$HOME/.netrc"
  test "$(stat -c %a "$HOME/.git-resource-submodule-credential-urls")" = 600
)

it_removes_old_submodule_app_helpers_on_reconfiguration() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  mock_submodule_apps
  local payload
  payload=$(submodule_app_payload)
  configure_credentials "$payload"
  configure_credentials "$payload"
  test "$(git config --global --get-all credential.https://github.example.com/org-b/child.helper | wc -l)" = 2
  payload=$(jq 'del(.source.submodule_credentials)' <<< "$payload")
  configure_credentials "$payload"
  test ! -e "$HOME/.git-resource-submodule-credential-urls"
  test -z "$(git config --global --get-regexp 'credential.*org-b/child' || true)"
  if credential_password other.example.com org-c/nested.git > "$TMPDIR/output" 2>/dev/null; then
    return 1
  fi
)

it_allows_cleanup_of_already_missing_settings() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  local scope marker="$HOME/managed-credentials"
  for scope in host repository; do
    printf 'https://github.example.com/org/repo\n' > "$marker"
    clear_https_credentials "$marker" "$scope"
    test ! -e "$marker"
  done
)

it_preserves_tracking_files_when_git_config_cleanup_fails() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  printf '[invalid config\n' > "$HOME/.gitconfig"
  local scope marker
  for scope in host repository; do
    if [[ $scope == host ]]; then
      marker="$HOME/.git-resource-github-app-host"
    else
      marker="$HOME/.git-resource-submodule-credential-urls"
    fi
    printf 'https://github.example.com/org/repo\n' > "$marker"
    if clear_https_credentials "$marker" "$scope" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
      return 1
    fi
    test -s "$marker"
    test ! -s "$TMPDIR/output"
    test -s "$TMPDIR/error"
    if [[ $scope == host ]]; then
      if setup_github_app_credentials '{"source": {}}' > "$TMPDIR/output" 2> "$TMPDIR/error"; then
        return 1
      fi
    else
      if setup_submodule_https_credentials '{"source": {}}' > "$TMPDIR/output" 2> "$TMPDIR/error"; then
        return 1
      fi
    fi
    test -s "$marker"
  done
)

it_can_retry_cleanup_after_a_partial_failure() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  local url=https://github.example.com/org/repo marker="$HOME/managed-credentials"
  git config --global "credential.$url.helper" mock-helper
  git config --global "credential.$url.useHttpPath" true
  printf '%s\n' "$url" > "$marker"
  git() {
    if [[ ${!#} == *.useHttpPath ]]; then
      return 2
    fi
    command git "$@"
  }
  local status=0
  clear_https_credentials "$marker" repository || status=$?
  test "$status" = 2
  test -s "$marker"
  test "$(command git config --global --get "credential.$url.useHttpPath")" = true
  unset -f git
  clear_https_credentials "$marker" repository
  test ! -e "$marker"
  if git config --global --get "credential.$url.useHttpPath"; then
    return 1
  fi
)

it_supports_user_installations_and_submodule_api_overrides() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  local payload
  payload=$(submodule_app_payload | jq '
    .source.submodule_credentials = [.source.submodule_credentials[0]] |
    .source.submodule_credentials[0] |= (
      del(.github_app_org) | .url = "https://github.example.com/personal/child.git" |
      .github_app_user = "personal" | .github_app_repo = "child" |
      .github_api_url = "https://api.example.com/custom/v3/" |
      .github_api_version = "2022-11-28"
    )')
  create_github_app_jwt() { echo mock-jwt; }
  get_github_app_install_id() {
    test "$1" = https://api.example.com/custom/v3 || return 1
    test "$3" = '' || return 1
    test "$4" = personal || return 1
    test "$5" = child || return 1
    test "$6" = 2022-11-28 || return 1
    echo 202
  }
  get_github_app_access_token() { echo token-202; }
  configure_credentials "$payload"
  test "$(credential_password github.example.com personal/child.git)" = token-202
)

it_preserves_pat_and_ssh_credentials_alongside_submodule_apps() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  mock_submodule_apps
  local payload password
  password="quoted' \" \$(touch $TMPDIR/executed) \\value"
  payload=$(submodule_app_payload | jq --arg password "$password" '
    .source.uri = "git@github.example.com:org-a/parent.git" |
    .source.submodule_credentials += [
      {host: "pat.example.com", username: "pat-user", password: "legacy-pat"},
      {url: "https://github.example.com/org-d/pat.git", username: "personal-user", password: $password},
      {url: "git@ssh.example.com:org/repo.git", private_key: "mock-ssh-key"}
    ]')
  configure_credentials "$payload"
  grep -q '^machine pat.example.com login pat-user password legacy-pat$' "$HOME/.netrc"
  test "$(wc -l < "$HOME/.netrc")" = 1
  test "$(credential_password github.example.com org-d/pat.git)" = "$password"
  test "$(credential_password github.example.com org-b/child.git)" = token-202
  test ! -e "$TMPDIR/executed"
)

it_rejects_invalid_submodule_app_configuration_before_signing() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  create_github_app_jwt() { touch "$TMPDIR/signing-called"; echo mock-jwt; }
  local mutation payload
  for mutation in \
    'del(.source.submodule_credentials[0].url)' \
    'del(.source.submodule_credentials[0].github_app_id)' \
    'del(.source.submodule_credentials[0].github_app_private_key)' \
    'del(.source.submodule_credentials[0].github_app_org)' \
    '.source.submodule_credentials[0].github_app_private_key = 123' \
    '.source.submodule_credentials[0].url = "http://github.example.com/org-b/child.git"' \
    '.source.submodule_credentials[0].url = "https://github.example.com/.git"' \
    '.source.submodule_credentials[0].github_api_url = "https://secret@api.example.com"' \
    '.source.submodule_credentials[0].github_api_version = "bad-version"' \
    '.source.submodule_credentials[0].password = "secret-pat"' \
    '.source.submodule_credentials[0].private_key = "secret-ssh-key"' \
    '.source.submodule_credentials[1] = .source.submodule_credentials[0]' \
    '.source.submodule_credentials[1] = (.source.submodule_credentials[0] | .url = "https://github.example.com/org-b/child")' \
    '.source.submodule_credentials[1] = (.source.submodule_credentials[0] | .url = "https://github.example.com:443/org-b/child.git")' \
    '.source.submodule_credentials += [{url: "https://github.example.com/org-b/child.git", username: "user", password: "secret-pat"}]' \
    '.source.submodule_credentials[0].url = .source.uri'; do
    payload=$(submodule_app_payload | jq "$mutation")
    if setup_submodule_https_credentials "$payload" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
      echo "invalid App submodule credentials should fail" >&2
      return 1
    fi
    test ! -e "$TMPDIR/signing-called"
    test ! -s "$TMPDIR/output"
    test -s "$TMPDIR/error"
    ! grep -q secret "$TMPDIR/error"
  done
)

it_propagates_submodule_app_authentication_failure() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  create_github_app_jwt() { echo mock-jwt; }
  get_github_app_install_id() { echo "mock installation failure" >&2; return 1; }
  get_github_app_access_token() { touch "$TMPDIR/token-called"; echo mock-token; }
  if configure_credentials "$(submodule_app_payload)" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
    return 1
  fi
  test ! -e "$TMPDIR/token-called"
  test ! -s "$TMPDIR/output"
  grep -q 'mock installation failure' "$TMPDIR/error"
  test -z "$(git config --global --get-regexp '^credential\.' || true)"
)

it_clones_private_recursive_submodules_with_multiple_apps() (
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME" "$TMPDIR/bare"
  git config --global protocol.file.allow always
  openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost \
    -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' \
    -keyout "$TMPDIR/server.key" -out "$TMPDIR/server.crt" > /dev/null 2>&1
  python3 "$test_dir/fixtures/github_app_server.py" "$TMPDIR" &
  local server_pid=$!
  trap 'kill "$server_pid" 2>/dev/null || true; wait "$server_pid" 2>/dev/null || true' EXIT
  local attempt
  for attempt in {1..100}; do
    [[ ! -s "$TMPDIR/port" ]] || break
    sleep 0.05
  done
  test -s "$TMPDIR/port"
  local port
  port=$(cat "$TMPDIR/port")
  export CURL_CA_BUNDLE="$TMPDIR/server.crt" GIT_SSL_CAINFO="$TMPDIR/server.crt"
  export NO_PROXY=localhost,127.0.0.1

  local nested child parent pat_repo same_repo key payload ref
  nested=$(init_repo)
  git clone -q --bare "$nested" "$TMPDIR/bare/org-c/nested.git"
  child=$(init_repo)
  git -C "$child" submodule add -q "$nested" nested
  git -C "$child" config -f .gitmodules submodule.nested.url "https://127.0.0.1:$port/org-c/nested.git"
  git -C "$child" add .gitmodules
  git -C "$child" -c user.name=test -c user.email=test@example.com commit -qm 'add nested submodule'
  git clone -q --bare "$child" "$TMPDIR/bare/org-b/child.git"
  pat_repo=$(init_repo)
  git clone -q --bare "$pat_repo" "$TMPDIR/bare/org-d/pat.git"
  same_repo=$(init_repo)
  git clone -q --bare "$same_repo" "$TMPDIR/bare/org-a/same.git"
  parent=$(init_repo)
  git -C "$parent" submodule add -q "$child" child
  git -C "$parent" submodule add -q "$pat_repo" pat
  git -C "$parent" submodule add -q "$same_repo" same
  git -C "$parent" config -f .gitmodules submodule.child.url '../../org-b/child.git'
  git -C "$parent" config -f .gitmodules submodule.pat.url "https://localhost:$port/org-d/pat.git"
  git -C "$parent" config -f .gitmodules submodule.same.url "https://localhost:$port/org-a/same.git"
  git -C "$parent" add .gitmodules
  git -C "$parent" -c user.name=test -c user.email=test@example.com commit -qm 'add private submodules'
  git -C "$parent" tag smoke-tag
  git clone -q --bare "$parent" "$TMPDIR/bare/org-a/parent.git"
  ref=$(git -C "$parent" rev-parse HEAD)
  key=$(get_github_app_private_key)
  payload=$(jq -n --arg port "$port" --arg key "$key" --arg ref "$ref" '{
    source: {
      uri: ("https://localhost:" + $port + "/org-a/parent.git"), branch: "master",
      github_app_id: "101", github_app_private_key: $key, github_app_org: "org-a",
      github_api_version: "2026-03-10",
      submodule_credentials: [
        {url: ("https://localhost:" + $port + "/org-b/child.git"), github_app_id: "202",
         github_app_private_key: $key, github_app_org: "org-b"},
        {url: ("https://127.0.0.1:" + $port + "/org-c/nested.git"), github_app_id: "303",
         github_app_private_key: $key, github_app_org: "org-c", github_api_version: "2022-11-28"},
        {url: ("https://localhost:" + $port + "/org-d/pat.git"), username: "pat-user", password: "pat-token"}
      ]
    }, version: {ref: $ref}
  }')
  "$resource_dir/in" "$TMPDIR/destination" <<< "$payload" > "$TMPDIR/result"
  jq -e --arg ref "$ref" '.version.ref == $ref' "$TMPDIR/result" > /dev/null
  test -f "$TMPDIR/destination/child/nested/.git"
  test -f "$TMPDIR/destination/pat/.git"
  test -f "$TMPDIR/destination/same/.git"
  test "$(git -C "$TMPDIR/destination/child/nested" rev-parse HEAD)" = "$(git -C "$nested" rev-parse HEAD)"
  grep -q '"repository": "org-b/child.git", "credential": "app-202"' "$TMPDIR/requests"
  grep -q '"repository": "org-c/nested.git", "credential": "app-303"' "$TMPDIR/requests"
  grep -q '"repository": "org-d/pat.git", "credential": "pat"' "$TMPDIR/requests"
  ! grep -q '"repository": "org-b/child.git", "credential": "app-101"' "$TMPDIR/requests"
  ! grep -q '"repository": "org-c/nested.git", "credential": "app-202"' "$TMPDIR/requests"

  payload=$(jq '.source.version_type = "tags" | .version = {tag: "smoke-tag"}' <<< "$payload")
  "$resource_dir/in" "$TMPDIR/tags-destination" <<< "$payload" > "$TMPDIR/tags-result"
  test -f "$TMPDIR/tags-destination/child/nested/.git"

  touch "$TMPDIR/deny-child"
  if "$resource_dir/in" "$TMPDIR/denied-destination" <<< "$payload" > "$TMPDIR/denied-result" 2> "$TMPDIR/denied-error"; then
    echo "denied submodule repository must fail the get" >&2
    return 1
  fi
  test ! -s "$TMPDIR/denied-result"
  ! grep -q 'token-202' "$TMPDIR/denied-error"
  ! grep -q '"repository": "org-b/child.git", "credential": "app-101"' "$TMPDIR/requests"
  rm -f "$TMPDIR/deny-child"

  git clone -q --bare "$parent" "$TMPDIR/bare/org-e/pat-parent.git"
  payload=$(jq --arg port "$port" --arg ref "$ref" '
    del(.source.github_app_id, .source.github_app_private_key, .source.github_app_org, .source.version_type) |
    .source.uri = ("https://localhost:" + $port + "/org-e/pat-parent.git") |
    .source.username = "pat-user" | .source.password = "pat-token" |
    .source.credential_hosts = ["localhost"] | .version = {ref: $ref} |
    .source.submodule_credentials += [{
      url: ("https://localhost:" + $port + "/org-a/same.git"), github_app_id: "101",
      github_app_private_key: .source.submodule_credentials[0].github_app_private_key,
      github_app_org: "org-a"
    }]' <<< "$payload")
  "$resource_dir/in" "$TMPDIR/pat-parent-destination" <<< "$payload" > "$TMPDIR/pat-parent-result"
  test -f "$TMPDIR/pat-parent-destination/child/nested/.git"
)

run it_selects_submodule_apps_by_repository_and_host
run it_removes_old_submodule_app_helpers_on_reconfiguration
run it_allows_cleanup_of_already_missing_settings
run it_preserves_tracking_files_when_git_config_cleanup_fails
run it_can_retry_cleanup_after_a_partial_failure
run it_supports_user_installations_and_submodule_api_overrides
run it_preserves_pat_and_ssh_credentials_alongside_submodule_apps
run it_rejects_invalid_submodule_app_configuration_before_signing
run it_propagates_submodule_app_authentication_failure
run it_clones_private_recursive_submodules_with_multiple_apps
