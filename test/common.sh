#!/bin/bash

set -e

source $(dirname $0)/helpers.sh
source "$resource_dir/common.sh"

it_has_no_url_in_metadata_when_remote_is_not_configured() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    cd $repo

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 0
}

it_has_no_url_in_metadata_when_remote_is_not_known() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")

    # set an unrecognized origin
    cd $repo
    git remote add origin git@whoknows.com:some/path/repo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 0
}

it_has_url_in_metadata_when_remote_is_github_scp() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://github.com/myorg/myrepo/commit/$ref"

    # set a github origin
    cd $repo
    git remote add origin git@github.com:myorg/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl

}

it_has_url_in_metadata_when_remote_is_github_ssh() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://github.com/myorg/myrepo/commit/$ref"

    # set a github origin
    cd $repo
    git remote add origin ssh://git@github.com/myorg/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl
}

it_has_url_in_metadata_when_remote_is_github_ssh_over_443() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://github.com:443/myorg/myrepo/commit/$ref"

    # set a github origin
    cd $repo
    git remote add origin ssh://git@github.com:443/myorg/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl
}

it_has_url_in_metadata_when_remote_is_github_https() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://github.com/myorg/myrepo/commit/$ref"

    # set a github origin
    cd $repo
    git remote add origin https://github.com/myorg/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl
}

it_has_url_in_metadata_when_remote_is_likely_github_enterprise() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://github.company.com/myorg/myrepo/commit/$ref"

    # set a github enterprise origin
    cd $repo
    git remote add origin https://github.company.com/myorg/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl
}

it_has_url_in_metadata_when_remote_is_gitlab() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://gitlab.com/myorg/mygroup/myrepo/-/commit/$ref"

    # set a gitlab origin with nested groups
    cd $repo
    git remote add origin https://gitlab.com/myorg/mygroup/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl
}

it_has_url_in_metadata_when_remote_is_bitbucket() {
    local repo=$(init_repo)
    local ref=$(make_commit $repo "")
    local expectedUrl="https://bitbucket.com/myteam/myrepo/commits/$ref"

    # set a bitbucket ssh origin
    cd $repo
    git remote add origin ssh://git@bitbucket.com/myteam/myrepo.git

    test $(git_metadata | jq -r '. | map(select(.name == "url")) | length') = 1
    test $(git_metadata | jq -r '.[] | select(.name == "url") | .value') = $expectedUrl
}

it_truncates_large_messages() {
    local repo=$(init_repo)
    local message=$(cat /dev/urandom | tr -dc A-Z | head -c 20000 ; echo '')
    local ref=$(make_commit $repo $message)
    cd $repo

    test $(git_metadata | jq -r '.[] | select(.name == "message") | .value' | wc -m) = 10241
}

it_creates_github_app_jwt() {
    local client_id="some_client_id"
    local pem=$(get_github_app_private_key)
    local iat="1787583518"
    local exp="1787584178"
    local jwt=$(create_github_app_jwt "$client_id" "$pem" "$iat" "$exp")

    local header_schema='{
        "typ": "",
        "alg": ""
    }'
    local payload_schema='{
        "iat": "",
        "exp": "",
        "iss": ""
    }'

    # extract segments, fix padding, and decode
    local header_json=$(echo -n "$jwt" | cut -d'.' -f1 | sed 's/-/+/g; s/_/\//g' | awk '{ ext = length($0) % 4; if (ext == 2) { print $0 "==" } else if (ext == 3) { print $0 "=" } else { print $0 } }' | base64 -d)
    local payload_json=$(echo -n "$jwt" | cut -d'.' -f2 | sed 's/-/+/g; s/_/\//g' | awk '{ ext = length($0) % 4; if (ext == 2) { print $0 "==" } else if (ext == 3) { print $0 "=" } else { print $0 } }' | base64 -d)

    # validate there are no unknown keys
    local unknown_header_keys=$(echo "$header_schema" "$header_json" | jq --slurp '(.[0] | keys_unsorted) - (.[1] | keys_unsorted)')
    test $(jq -r 'length > 0' <<< $unknown_header_keys) = "false"
    local unknown_payload_keys=$(echo "$payload_schema" "$payload_json" | jq --slurp '(.[0] | keys_unsorted) - (.[1] | keys_unsorted)')
    test $(jq -r 'length > 0' <<< $unknown_payload_keys) = "false"

    # validate expected header values
    test $(jq -r .typ <<< "$header_json") = "JWT"
    test $(jq -r .alg <<< "$header_json") = "RS256"

    # validate expected payload values
    test $(jq -r .iat <<< "$payload_json") = "1787583518"
    test $(jq -r .exp <<< "$payload_json") = "1787584178"
    test $(jq -r .iss <<< "$payload_json") = "some_client_id"

    # keep the signature in base64
    local signature=$(echo -n "$jwt" | cut -d'.' -f3)
    test -n "$signature"

    # get the header and payload segments as a single string, we know it has what we expect
    # due to above tests, verify the signature
    local header_and_payload=$(echo -n "$jwt" | cut -d'.' -f1,2)
    local expected_signature=$(openssl dgst -sha256 -sign <(echo -n "${pem}") <(echo -n "${header_and_payload}") | base64 | tr -d '=' | tr '/+' '_-' | tr -d '\n')
    test -n "$expected_signature"
    test "$signature" = "$expected_signature"
}

it_gets_github_app_install_id_when_user_set() {
    local base_api_url="https://api.company.ghe.com"
    local jwt="my-jwt"
    local org=""
    local user="company_user"
    local repo=""

    curl() {
      assert_github_app_curl_request GET https://api.company.ghe.com/users/company_user/installation my-jwt 2022-11-28 "$@" || return 1
      mock_github_app_curl_response '{"id": 999911}' 200 "$@"
    }
    test $(get_github_app_install_id "$base_api_url" "$jwt" "$org" "$user" "$repo") = 999911
    unset curl
}

it_gets_github_app_install_id_when_org_set() {
    local base_api_url="https://api.something.ghe.com"
    local jwt="fakejwt"
    local org="an_org"
    local user=""
    local repo=""

    curl() {
      assert_github_app_curl_request GET https://api.something.ghe.com/orgs/an_org/installation fakejwt 2022-11-28 "$@" || return 1
      mock_github_app_curl_response '{"id": 123456}' 200 "$@"
    }
    test $(get_github_app_install_id "$base_api_url" "$jwt" "$org" "$user" "$repo") = "123456"
    unset curl
}

it_gets_github_app_install_id_when_user_repo_set() {
    local base_api_url="https://api.github.com"
    local jwt="dummyjwt"
    local org=""
    local user="gh_user"
    local repo="a-concourse-resource"

    curl() {
      assert_github_app_curl_request GET https://api.github.com/repos/gh_user/a-concourse-resource/installation dummyjwt 2022-11-28 "$@" || return 1
      mock_github_app_curl_response '{"id": 56421}' 200 "$@"
    }
    test $(get_github_app_install_id "$base_api_url" "$jwt" "$org" "$user" "$repo") = "56421"
    unset curl
}

it_gets_github_app_access_token() {
    local base_api_url="https://api.ourcompany.github.com"
    local jwt="some-jwt"
    local install_id="41234"

    curl() {
      assert_github_app_curl_request POST https://api.ourcompany.github.com/app/installations/41234/access_tokens some-jwt 2022-11-28 "$@" || return 1
      mock_github_app_curl_response '{"token": "mytoken"}' 201 "$@"
    }
    test $(get_github_app_access_token "$base_api_url" "$jwt" "$install_id") = "mytoken"
    unset curl
}

it_fails_when_github_app_has_invalid_private_key() {
    local input="{
        \"source\": {
            \"uri\": \"https://fakecompany.ghe.com/concourse/git-resource\",
            \"github_app_id\": \"56789\",
            \"github_app_private_key\": \"garbage key\",
            \"github_app_org\": \"some-org\"
        }
    }"
    local err_code=0

    setup_github_app_credentials "${input}" || {
      err_code=1
    }

    test $err_code = 1
}

it_has_no_credential_helper_when_github_app_not_configured() {
      local input="{
          \"source\": {
              \"uri\": \"https://github.com/some-user/some-repo\"
          }
      }"

      setup_github_app_credentials "${input}"

      test -z "$(git config get --global credential.https://github.com.helper || true)"
}

it_preserves_pat_auth_when_all_app_settings_are_empty() (
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    local input
    input=$(jq -n '{source: {
      uri: "https://github.example.com/org/repo.git",
      username: "pat-user", password: "pat-token",
      github_app_id: "", github_app_private_key: null, github_app_org: ""
    }}')
    setup_github_app_credentials "$input"
    configure_credentials "$input"
    grep -q '^default login pat-user password pat-token$' "$HOME/.netrc"
    if git config --global --get-regexp '^credential\.'; then
      return 1
    fi
)

it_errors_when_github_app_missing_private_key() {
      local input="{
          \"source\": {
              \"uri\": \"https://github.com/some-user/some-repo\",
              \"github_app_id\": \"56789\",
              \"github_app_user\": \"my-user\",
              \"github_app_repo\": \"my-repo\"
          }
      }"

       if setup_github_app_credentials "${input}" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
         return 1
       fi
       test ! -s "$TMPDIR/output"
       grep -q 'GitHub App credentials require' "$TMPDIR/error"

      test -z "$(git config get --global credential.https://github.com.helper || true)"
}

it_errors_when_github_app_missing_app_id() {
      local input="{
          \"source\": {
              \"uri\": \"https://github.com/some-user/some-repo\",
              \"github_app_private_key\": $(get_github_app_private_key_json),
              \"github_app_user\": \"my-user\"
          }
      }"

       if setup_github_app_credentials "${input}" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
         return 1
       fi
       test ! -s "$TMPDIR/output"
       grep -q 'GitHub App credentials require' "$TMPDIR/error"

      test -z "$(git config get --global credential.https://github.com.helper || true)"
}

it_errors_when_github_app_missing_target() {
      local input="{
          \"source\": {
              \"uri\": \"https://github.com/some-user/some-repo\",
              \"github_app_id\": \"99999\",
              \"github_app_private_key\": $(get_github_app_private_key_json)
          }
      }"

       if setup_github_app_credentials "${input}" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
         return 1
       fi
       test ! -s "$TMPDIR/output"
       grep -q 'GitHub App credentials require' "$TMPDIR/error"

      test -z "$(git config get --global credential.https://github.com.helper || true)"
}

it_sets_credential_helper_for_org_github_app() {
    local input="{
        \"source\": {
            \"uri\": \"https://fakecompany.ghe.com/concourse/git-resource\",
            \"github_app_id\": \"56789\",
            \"github_app_private_key\": $(get_github_app_private_key_json),
            \"github_app_org\": \"some-org\"
        }
    }"

    create_github_app_jwt() {
      local client_id=$1

      test "$client_id" = "56789" || return 1

      echo "test-jwt"
    }

    get_github_app_install_id() {
      local base_api_url=$1
      local jwt=$2
      local org=$3
      local user=$4
      local repo=$5

      test "$base_api_url" = "https://api.fakecompany.ghe.com" || return 1
      test "$jwt" = "test-jwt" || return 1
      test "$org" = "some-org" || return 1
      test -z "${user}" || return 1
      test -z "${repo}" || return 1

      echo "95432"
    }

    get_github_app_access_token()  {
      local base_api_url=$1
      local jwt=$2
      local install_id=$3

      test "$base_api_url" = "https://api.fakecompany.ghe.com" || return 1
      test "$jwt" = "test-jwt" || return 1
      test "$install_id" = "95432" || return 1

      echo "a-token"
    }

    export -f create_github_app_jwt get_github_app_install_id get_github_app_access_token
    setup_github_app_credentials "${input}"

    assert_git_credentials https://fakecompany.ghe.com/org/repo.git x-access-token a-token

    # clean up tests
    unset create_github_app_jwt get_github_app_install_id get_github_app_access_token
    git config unset --global credential.https://fakecompany.ghe.com.helper
}

it_sets_credential_helper_for_user_github_app() {
    local input="{
        \"source\": {
            \"uri\": \"https://github.com/test-user/test-repo\",
            \"github_app_id\": \"99999\",
            \"github_app_private_key\": $(get_github_app_private_key_json),
            \"github_app_user\": \"the-user\"
        }
    }"

    create_github_app_jwt() {
      local client_id=$1

      test "$client_id" = "99999" || return 1

      echo "test-jwt2"
    }

    get_github_app_install_id() {
      local base_api_url=$1
      local jwt=$2
      local org=$3
      local user=$4
      local repo=$5

      test "$base_api_url" = "https://api.github.com" || return 1
      test "$jwt" = "test-jwt2" || return 1
      test -z "$org" || return 1
      test "$user" = "the-user" || return 1
      test -z "$repo" || return 1

      echo "555555"
    }

    get_github_app_access_token()  {
      local base_api_url=$1
      local jwt=$2
      local install_id=$3

      test "$base_api_url" = "https://api.github.com" || return 1
      test "$jwt" = "test-jwt2" || return 1
      test "$install_id" = "555555" || return 1

      echo "a-token2"
    }

    export -f create_github_app_jwt get_github_app_install_id get_github_app_access_token
    setup_github_app_credentials "${input}"

    assert_git_credentials https://github.com/org/repo.git x-access-token a-token2

    # clean up tests
    unset create_github_app_jwt get_github_app_install_id get_github_app_access_token
    git config unset --global credential.https://github.com.helper
}

it_sets_credential_helper_for_repo_github_app() {
    local input="{
        \"source\": {
            \"uri\": \"https://mycompany.ghe.com/test-user/test-repo\",
            \"github_app_id\": \"90210\",
            \"github_app_private_key\": $(get_github_app_private_key_json),
            \"github_app_user\": \"the-user\",
            \"github_app_repo\": \"the-repo\"
        }
    }"

    create_github_app_jwt() {
      local client_id=$1

      test "$client_id" = "90210" || return 1

      echo "test-jwt3"
    }

    get_github_app_install_id() {
      local base_api_url=$1
      local jwt=$2
      local org=$3
      local user=$4
      local repo=$5

      test "$base_api_url" = "https://api.mycompany.ghe.com" || return 1
      test "$jwt" = "test-jwt3" || return 1
      test -z "$org" || return 1
      test "$user" = "the-user" || return 1
      test "$repo" = "the-repo" || return 1

      echo "111111"
    }

    get_github_app_access_token()  {
      local base_api_url=$1
      local jwt=$2
      local install_id=$3

      test "$base_api_url" = "https://api.mycompany.ghe.com" || return 1
      test "$jwt" = "test-jwt3" || return 1
      test "$install_id" = "111111" || return 1

      echo "a-token3"
    }

    export -f create_github_app_jwt get_github_app_install_id get_github_app_access_token
    setup_github_app_credentials "${input}"

    assert_git_credentials https://mycompany.ghe.com/org/repo.git x-access-token a-token3

    # clean up tests
    unset create_github_app_jwt get_github_app_install_id get_github_app_access_token
    git config unset --global credential.https://mycompany.ghe.com.helper
}

github_app_api_url_for_test() {
    local source credentials
    source=$(jq -cn --arg uri "$1" --arg api_url "${2:-}" '{uri: $uri,
      github_app_id: "1", github_app_private_key: "mock-key", github_app_org: "org",
      github_api_url: $api_url}')
    credentials=$(prepare_https_credentials "$source") || return 1
    jq -r '.github_api_url' <<< "$credentials"
}

it_resolves_github_app_api_urls() {
    test "$(github_app_api_url_for_test https://github.com/org/repo.git)" = "https://api.github.com"
    test "$(github_app_api_url_for_test https://company.ghe.com/org/repo.git)" = "https://api.company.ghe.com"
    test "$(github_app_api_url_for_test https://github.tools.sap/org/repo.git)" = "https://github.tools.sap/api/v3"
    test "$(github_app_api_url_for_test https://github.tools.sap:8443/org/repo.git)" = "https://github.tools.sap:8443/api/v3"
    test "$(github_app_api_url_for_test https://GITHUB.COM/org/repo.git)" = "https://api.github.com"
    test "$(github_app_api_url_for_test https://GITHUB.COM:443/org/repo.git)" = "https://api.github.com"
    test "$(github_app_api_url_for_test https://notghe.com/org/repo.git)" = "https://notghe.com/api/v3"
}

it_honors_github_app_api_url_override() {
    test "$(github_app_api_url_for_test https://github.tools.sap/org/repo.git https://api.example.com/custom/api///)" = "https://api.example.com/custom/api"
    test "$(github_app_api_url_for_test https://github.com/org/repo.git https://api.example.com)" = "https://api.example.com"
}

it_rejects_invalid_github_app_urls() {
    local invalid
    for invalid in \
      http://github.tools.sap/org/repo \
      https://user:password@github.tools.sap/org/repo \
      https://github.tools.sap/org/repo?query=1 \
      https://github.tools.sap/org/repo#fragment \
      'https://github.tools.sap/org/repo with spaces' \
      'https://github.tools.sap\\evil/org/repo' \
      'https://github.tools.sap/org\\repo' \
      https://github.tools.sap:invalid/org/repo; do
      if github_app_api_url_for_test "$invalid" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
        echo "unexpected success for invalid repository URL" >&2
        return 1
      fi
      test ! -s "$TMPDIR/output"
      test -s "$TMPDIR/error"
      if github_app_api_url_for_test https://github.com/org/repo "$invalid" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
        echo "unexpected success for invalid API URL" >&2
        return 1
      fi
      test ! -s "$TMPDIR/output"
      test -s "$TMPDIR/error"
    done
    if github_app_api_url_for_test https://github.tools.sap > "$TMPDIR/output" 2> "$TMPDIR/error"; then
      return 1
    fi
    test ! -s "$TMPDIR/output"
    test -s "$TMPDIR/error"
}

it_sets_enterprise_github_app_credentials_on_git_host() (
    # Isolate global configuration and function mocks from other tests.
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    local input
    input=$(jq -n '{source: {
      uri: "https://github.tools.sap:8443/org/repo.git",
      github_app_id: "123",
      github_app_private_key: "mock-key",
      github_app_org: "org"
    }}')

    create_github_app_jwt() { echo "mock-jwt"; }
    get_github_app_install_id() {
      test "$1" = "$expected_api_url" || return 1
      test "$2" = "mock-jwt" || return 1
      test "$3" = "org" || return 1
      echo "456"
    }
    get_github_app_access_token() {
      test "$1" = "$expected_api_url" || return 1
      test "$2" = "mock-jwt" || return 1
      test "$3" = "456" || return 1
      echo "mock-token"
    }

    local expected_api_url="https://github.tools.sap:8443/api/v3"
    setup_github_app_credentials "$input"
    assert_git_credentials https://github.tools.sap:8443/org/repo.git x-access-token mock-token

    expected_api_url="https://api.example.com/custom/api"
    input=$(jq --arg url "$expected_api_url/" '.source.github_api_url = $url' <<< "$input")
    setup_github_app_credentials "$input"
    assert_git_credentials https://github.tools.sap:8443/org/repo.git x-access-token mock-token
    test -z "$(git config --global --get credential.https://api.example.com.helper || true)"
)

it_rejects_invalid_api_url_before_github_app_authentication() (
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    local input
    input=$(jq -n '{source: {
      uri: "https://github.tools.sap/org/repo.git",
      github_app_id: "123",
      github_app_private_key: "mock-key",
      github_app_org: "org",
      github_api_url: "https://user:password@api.example.com/api/v3"
    }}')
    create_github_app_jwt() { touch "$TMPDIR/signing-called"; echo "mock-jwt"; }
    if setup_github_app_credentials "$input" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
      return 1
    fi
    test ! -e "$TMPDIR/signing-called"
    test ! -s "$TMPDIR/output"
    test -s "$TMPDIR/error"
    test -z "$(git config --global --get-regexp '^credential\.' || true)"
    ! grep -q 'user:password' "$TMPDIR/error"
)

it_requests_enterprise_installations_with_configured_api_version() (
    source "$resource_dir/common.sh"
    local base_api_url="https://github.tools.sap/api/v3"
    local expected_url
    curl() {
      assert_github_app_curl_request GET "$expected_url" mock-jwt 2026-03-10 "$@" || return 1
      mock_github_app_curl_response '{"id": 123}' 200 "$@"
    }
    expected_url="$base_api_url/orgs/org/installation"
    test "$(get_github_app_install_id "$base_api_url" mock-jwt org '' '' 2026-03-10)" = 123
    expected_url="$base_api_url/users/user/installation"
    test "$(get_github_app_install_id "$base_api_url" mock-jwt '' user '' 2026-03-10)" = 123
    expected_url="$base_api_url/repos/org/repo/installation"
    test "$(get_github_app_install_id "$base_api_url" mock-jwt '' org repo 2026-03-10)" = 123
)

it_propagates_github_api_version_to_both_requests() (
    source "$resource_dir/common.sh"
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    local input expected_api_version=2026-03-10 mock_access_token=ghs_mock-token
    input=$(jq -n '{source: {
      uri: "https://github.tools.sap/org/repo.git",
      github_app_id: "123", github_app_private_key: "mock-key",
      github_app_org: "org", github_api_version: "2026-03-10"
    }}')
    create_github_app_jwt() { echo mock-jwt; }
    curl() {
      local url=${!#}
      case "$url" in
        https://github.tools.sap/api/v3/orgs/org/installation)
          assert_github_app_curl_request GET "$url" mock-jwt "$expected_api_version" "$@" || return 1
          touch "$TMPDIR/install-called"
          mock_github_app_curl_response '{"id": 123}' 200 "$@" ;;
        https://github.tools.sap/api/v3/app/installations/123/access_tokens)
          assert_github_app_curl_request POST "$url" mock-jwt "$expected_api_version" "$@" || return 1
          touch "$TMPDIR/token-called"
          mock_github_app_curl_response "{\"token\": \"$mock_access_token\"}" 201 "$@" ;;
        *) return 1 ;;
      esac
    }
    setup_github_app_credentials "$input"
    test -e "$TMPDIR/install-called"
    test -e "$TMPDIR/token-called"
    assert_git_credentials https://github.tools.sap/org/repo.git x-access-token ghs_mock-token
    expected_api_version=2022-11-28
    mock_access_token=ghs_renewed-token
    input=$(jq 'del(.source.github_api_version)' <<< "$input")
    setup_github_app_credentials "$input"
    assert_git_credentials https://github.tools.sap/org/repo.git x-access-token ghs_renewed-token
    test -z "$(find "$TMPDIR" -maxdepth 1 -name 'git-resource-github-response.*')"
)

it_rejects_invalid_github_api_versions_before_signing() (
    source "$resource_dir/common.sh"
    local version input
    create_github_app_jwt() { touch "$TMPDIR/signing-called"; echo mock-jwt; }
    for version in '"not-a-date"' '""' '123' 'false' '[]' '{}' '"2022-11-28\n"' '"2022-11-28\r\nInjected: header"'; do
      input=$(jq -n --argjson version "$version" '{source: {
        uri: "https://github.tools.sap/org/repo.git",
        github_app_id: "123", github_app_private_key: "mock-key",
        github_app_org: "org", github_api_version: $version
      }}')
      if setup_github_app_credentials "$input" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
        return 1
      fi
      test ! -e "$TMPDIR/signing-called"
      test ! -s "$TMPDIR/output"
      grep -q 'github_api_version must be' "$TMPDIR/error"
    done
)

it_rejects_github_app_http_and_transport_failures() (
    source "$resource_dir/common.sh"
    local failure mock_http_status mock_curl_status operation
    curl() {
      mock_github_app_curl_response '{"id": 123, "token": "secret-token", "message": "secret-response"}' "$mock_http_status" "$@"
      echo "secret-jwt secret-curl-error" >&2
      return "$mock_curl_status"
    }
    for failure in 401:22 403:22 404:22 410:22 500:22 302:0 000:6 000:7 000:28 000:60; do
      mock_http_status=${failure%:*}
      mock_curl_status=${failure#*:}
      for operation in install token; do
        if [[ $operation == install ]]; then
          if get_github_app_install_id https://github.tools.sap/api/v3 secret-jwt org '' '' \
            > "$TMPDIR/output" 2> "$TMPDIR/error"; then return 1; fi
        else
          if get_github_app_access_token https://github.tools.sap/api/v3 secret-jwt 123 \
            > "$TMPDIR/output" 2> "$TMPDIR/error"; then return 1; fi
        fi
        test ! -s "$TMPDIR/output"
        grep -q "curl exit $mock_curl_status, HTTP $mock_http_status" "$TMPDIR/error"
        ! grep -q secret "$TMPDIR/error"
        test -z "$(find "$TMPDIR" -maxdepth 1 -name 'git-resource-github-response.*')"
      done
    done
)

it_rejects_invalid_github_app_response_fields() (
    source "$resource_dir/common.sh"
    local mock_response
    curl() { mock_github_app_curl_response "$mock_response" 200 "$@"; }
    for mock_response in '' secret-malformed-json '{}' '{"id":null}' '{"id":false}' \
      '{"id":"123"}' '{"id":0}' '{"id":-1}' '{"id":1.5}' '[]' \
      '{"id":123} {"id":456}'; do
      if get_github_app_install_id https://github.tools.sap/api/v3 mock-jwt org '' '' \
        > "$TMPDIR/output" 2> "$TMPDIR/error"; then return 1; fi
      test ! -s "$TMPDIR/output"
      grep -q 'installation response is invalid' "$TMPDIR/error"
      ! grep -q secret "$TMPDIR/error"
    done
    for mock_response in '' secret-malformed-json '{}' '{"token":null}' '{"token":false}' \
      '{"token":123}' '{"token":""}' '{"token":"secret-token\n"}' '{"token":"secret-token\nextra"}' \
      '{"token":"secret-$(touch forbidden)"}' '[]' \
      '{"token":"secret-token"} {"token":"other-token"}'; do
      if get_github_app_access_token https://github.tools.sap/api/v3 mock-jwt 123 \
        > "$TMPDIR/output" 2> "$TMPDIR/error"; then return 1; fi
      test ! -s "$TMPDIR/output"
      grep -q 'access token response is invalid' "$TMPDIR/error"
      ! grep -q secret "$TMPDIR/error"
    done
)

it_stops_github_app_setup_on_failure_without_installing_credentials() (
    source "$resource_dir/common.sh"
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    local input stage
    input=$(jq -n '{source: {
      uri: "https://github.tools.sap/org/repo.git",
      github_app_id: "123", github_app_private_key: "secret-key",
      github_app_org: "org"
    }}')
    create_github_app_jwt() {
      echo mock-jwt
      [[ $stage != signing ]]
    }
    get_github_app_install_id() {
      touch "$TMPDIR/install-called"
      echo 123
      [[ $stage != install ]]
    }
    get_github_app_access_token() {
      touch "$TMPDIR/token-called"
      echo mock-token
      [[ $stage != token ]]
    }
    for stage in signing install token; do
      rm -f "$TMPDIR/install-called" "$TMPDIR/token-called"
      if setup_github_app_credentials "$input" > "$TMPDIR/output" 2> "$TMPDIR/error"; then
        return 1
      fi
      test ! -s "$TMPDIR/output"
      test -z "$(git config --global --get-regexp '^credential\.' || true)"
      if [[ $stage == signing ]]; then test ! -e "$TMPDIR/install-called"; fi
      if [[ $stage != token ]]; then test ! -e "$TMPDIR/token-called"; fi
      ! grep -q secret "$TMPDIR/error"
    done
)

run it_has_no_url_in_metadata_when_remote_is_not_configured
run it_has_no_url_in_metadata_when_remote_is_not_known

run it_has_url_in_metadata_when_remote_is_github_scp
run it_has_url_in_metadata_when_remote_is_github_ssh
run it_has_url_in_metadata_when_remote_is_github_ssh_over_443
run it_has_url_in_metadata_when_remote_is_github_https
run it_has_url_in_metadata_when_remote_is_likely_github_enterprise

run it_has_url_in_metadata_when_remote_is_gitlab
run it_has_url_in_metadata_when_remote_is_bitbucket
run it_truncates_large_messages

run it_creates_github_app_jwt
run it_gets_github_app_install_id_when_user_set
run it_gets_github_app_install_id_when_org_set
run it_gets_github_app_install_id_when_user_repo_set
run it_gets_github_app_access_token
run it_fails_when_github_app_has_invalid_private_key
run it_has_no_credential_helper_when_github_app_not_configured
run it_preserves_pat_auth_when_all_app_settings_are_empty
run it_errors_when_github_app_missing_private_key
run it_errors_when_github_app_missing_app_id
run it_errors_when_github_app_missing_target
run it_sets_credential_helper_for_org_github_app
run it_sets_credential_helper_for_user_github_app
run it_sets_credential_helper_for_repo_github_app
run it_resolves_github_app_api_urls
run it_honors_github_app_api_url_override
run it_rejects_invalid_github_app_urls
run it_sets_enterprise_github_app_credentials_on_git_host
run it_rejects_invalid_api_url_before_github_app_authentication
run it_requests_enterprise_installations_with_configured_api_version
run it_propagates_github_api_version_to_both_requests
run it_rejects_invalid_github_api_versions_before_signing
run it_rejects_github_app_http_and_transport_failures
run it_rejects_invalid_github_app_response_fields
run it_stops_github_app_setup_on_failure_without_installing_credentials
