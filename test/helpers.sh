#!/bin/bash

set -e -u

set -o pipefail

export TMPDIR_ROOT=$(mktemp -d /tmp/git-tests.XXXXXX)
trap "rm -rf $TMPDIR_ROOT" EXIT

if [ -d /opt/resource ]; then
  resource_dir=/opt/resource
else
  resource_dir=$(cd $(dirname $0)/../assets && pwd)
fi
test_dir=$(cd $(dirname $0) && pwd)
keygrip=276D99F5B65388AF85DF54B16B08EF0A44C617AC
fingerprint=A3E20CD6371D49E244B0730D1CDD25AEB0F5F8EF

run() {
  export TMPDIR=$(mktemp -d ${TMPDIR_ROOT}/git-tests.XXXXXX)

  echo -e 'running \e[33m'"$@"$'\e[0m...'
  eval "$@" 2>&1 | sed -e 's/^/  /g'
  echo ""
}

init_repo() {
  (
    set -e

    cd $(mktemp -d $TMPDIR/repo.XXXXXX)

    git init -q

    # Disable automatic gc/maintenance. git >= 2.54 forks background maintenance
    # (repack/prune/commit-graph) after commits; with the rapid commits some
    # tests create, this races the foreground commits and corrupts the fixture,
    # surfacing as flaky "could not read"/"unable to parse commit" failures.
    git config gc.auto 0
    git config maintenance.auto false

    # start with an initial commit
    local commit_date=$(_test_seq_date $(_test_next_seq .))
    GIT_COMMITTER_DATE="$commit_date" git \
      -c user.name='test' \
      -c user.email='test@example.com' \
      commit -q --allow-empty -m "init" \
      --date "$commit_date"

    # create some bogus branch
    git checkout -q -b bogus

    commit_date=$(_test_seq_date $(_test_next_seq .))
    GIT_COMMITTER_DATE="$commit_date" git \
      -c user.name='test' \
      -c user.email='test@example.com' \
      commit -q --allow-empty -m "commit on other branch" \
      --date "$commit_date"

    # back to master
    git checkout -q master

    # print resulting repo
    pwd
  )
}

init_repo_with_submodule() {
  local submodule=$(init_repo)
  make_commit $submodule >/dev/null
  make_commit $submodule >/dev/null

  local project=$(init_repo)
  git -C $project submodule add "file://$submodule" >/dev/null
  git -C $project commit -m "Adding Submodule" >/dev/null
  echo $project,$submodule
}

init_repo_with_named_submodule() {
  local name=$1
  local path=$2

  local submodule=$(init_repo)
  make_commit $submodule >/dev/null
  make_commit $submodule >/dev/null

  local project=$(init_repo)
  git -C $project submodule add --name $1 "file://$submodule" $2 >/dev/null
  git -C $project commit -m "Adding Submodule" >/dev/null
  echo $project,$submodule
}

init_repo_with_submodule_missing_path() {
  local name=$1
  local path=$2

  local submodule=$(init_repo)
  local project=$(init_repo)

  {
    make_commit $submodule
    make_commit $submodule

    git -C $project submodule add --name $name "file://$submodule" $path
    git -C $project commit -m "Adding Submodule"
    git -C $project rm $path
    git -C $project reset .gitmodules
    git -C $project checkout .gitmodules
    git -C $project commit -m "Breaking Submodule"
  } >&2

  echo $project,$submodule
}

init_repo_with_submodule_of_nested_submodule() {
  local submodule_and_nested_submodule=$(init_repo_with_submodule)
  local nested_submodule=$(echo $submodule_and_nested_submodule | cut -d "," -f2)
  local submodule=$(echo $submodule_and_nested_submodule | cut -d "," -f1)
  make_commit $submodule >/dev/null
  make_commit $submodule >/dev/null

  local project=$(init_repo)
  git -C $project submodule add "file://$submodule" >/dev/null
  git -C $project commit -m "Adding Submodule" >/dev/null
  echo $project,$submodule,$nested_submodule
}

fetch_head_ref() {
  local repo=$1

  git -C $repo rev-parse HEAD
}

# Per-repo monotonic counter used to give commits and waited tags distinct,
# deterministic timestamps. git's committer-date and tag creator-date have
# 1-second resolution; tests previously got distinct timestamps with `sleep 1`,
# which made the suite slow. The counter is persisted to a file so it survives
# the command-substitution subshells callers use.
_test_next_seq() {
  local repo=$1
  local seq_file="$repo/.git/.test_seq"
  local seq=$(( $(cat "$seq_file" 2>/dev/null || echo 0) + 1 ))
  echo "$seq" > "$seq_file"
  echo "$seq"
}

_test_seq_date() {
  date -u -d "@$(( 946684800 + $1 ))" "+%Y-%m-%d %H:%M:%S +0000"
}

make_commit_to_file_on_branch() {
  local repo=$1
  local file=$2
  local branch=$3
  local msg=${4-}

  # ensure branch exists
  if ! git -C $repo rev-parse --verify $branch &>/dev/null; then
    git -C $repo branch $branch master
  fi

  # switch to branch
  git -C $repo checkout -q $branch

  # modify file and commit
  echo x >> $repo/$file
  git -C $repo add $file

  if [ "$file" = "future-file" ]; then
    # if future-file, create a commit with date in the future
    # Usefull to veryfy if git rev-list return the real latest commit
    GIT_COMMITTER_DATE="$(date -R -d '1 year')" git -C $repo \
        -c user.name='test' \
        -c user.email='test@example.com' \
        commit -q -m "commit $(wc -l $repo/$file) $msg" \
        --date "$(date -R -d '1 year')"
  else
    local commit_date=$(_test_seq_date $(_test_next_seq $repo))
    GIT_COMMITTER_DATE="$commit_date" git -C $repo \
      -c user.name='test' \
      -c user.email='test@example.com' \
      commit -q -m "commit $(wc -l $repo/$file) $msg" \
      --date "$commit_date"
  fi

  # output resulting sha
  git -C $repo rev-parse HEAD
}

make_commit_to_file_on_branch_with_path() {
  local repo=$1
  local path=$2
  local file=$3
  local branch=$4
  local msg=${5-}

  # ensure branch exists
  if ! git -C $repo rev-parse --verify $branch &>/dev/null; then
    git -C $repo branch $branch master
  fi

  # switch to branch
  git -C $repo checkout -q $branch

  # modify file and commit
  mkdir -p $repo/$path
  echo x >> $repo/$path/$file
  git -C $repo add $path/$file
  local commit_date=$(_test_seq_date $(_test_next_seq $repo))
  GIT_COMMITTER_DATE="$commit_date" git -C $repo \
    -c user.name='test' \
    -c user.email='test@example.com' \
    commit -q -m "commit $(wc -l $repo/$path/$file) $msg" \
    --date "$commit_date"

  # output resulting sha
  git -C $repo rev-parse HEAD
}

make_commit_to_file() {
  make_commit_to_file_on_branch $1 $2 master "${3-}"
}

make_commit_to_branch() {
  make_commit_to_file_on_branch $1 some-file $2
}

make_commit() {
  make_commit_to_file $1 some-file "${2:-}"
}

make_commit_to_future() {
  make_commit_to_file $1 future-file "${2:-}"
}

make_commit_to_be_skipped() {
  make_commit_to_file $1 some-file "[ci skip]"
}

make_commit_to_be_skipped2() {
  make_commit_to_file $1 some-file "[skip ci]"
}


merge_branch() {
  local repo=$1
  local target=$2
  local branch=$3

  # switch to branch
  git -C $repo checkout -q $target

  # merge in branch
  git -C $repo merge -q --no-ff $branch

  # output resulting sha
  git -C $repo rev-parse HEAD
}

delete_public_key() {
  if gpg -k ${fingerprint} &> /dev/null; then
    gpg --batch --yes --delete-keys ${fingerprint}
  fi
}

gpg_fixture_repo_path() {
  echo "${test_dir}/gpg/fixture_repo.git"
}

git_crypt_fixture_repo_path() {
  echo "${test_dir}/git-crypt/fixture_repo.git"
}

git_crypt_fixture_key_path() {
  echo "${test_dir}/git-crypt/fixture_repo.key"
}

make_empty_commit() {
  local repo=$1
  local msg=${2-}

  local commit_date=$(_test_seq_date $(_test_next_seq $repo))
  GIT_COMMITTER_DATE="$commit_date" git -C $repo \
    -c user.name='test' \
    -c user.email='test@example.com' \
    commit -q --allow-empty -m "commit $msg" \
    --date "$commit_date"

  # output resulting sha
  git -C $repo rev-parse HEAD
}

make_annotated_tag() {
  local repo=$1
  local tag=$2
  local msg=$3
  local wait=${4:-false}

  if [ "$wait" == true ]; then
    # Give each successive waited tag a distinct, increasing creation date so tags
    # sort deterministically. The shared per-repo counter (see _test_next_seq) is
    # also bumped by commits, so commit and tag ordering interleaves correctly.
    GIT_COMMITTER_DATE="$(_test_seq_date $(_test_next_seq $repo))" \
        git -C $repo tag -f -a "$tag" -m "$msg"
  else
    git -C $repo tag -f -a "$tag" -m "$msg"
  fi

  git -C $repo describe --tags --abbrev=0
}

make_lightweight_tag() {
  local repo=$1
  local tag=$2
  local wait=${3:-false}

  if [ "$wait" == true ]; then
    # lightweight tags don't use $GIT_COMMITTER_DATE since they point to a
    # commit object with an existing creatordate. To ensure order of tag
    # creation is respected in our tests, create a new commit and make the
    # lightweight tag against that commit
    make_commit $repo
    git -C $repo tag -f "$tag"
  else
    git -C $repo tag -f "$tag"
  fi

  git -C $repo describe --tags --abbrev=0
}

check_uri() {
  jq -n --arg uri "$1" '{
    source: {
      uri: $uri
    }
  }' | ${resource_dir}/check | tee /dev/stderr
}

check_uri_unknown_key() {
    jq -n --arg uri "$1" '{
      source: {
        uri: $uri,
        some_key: "thats unknown"
      }
    }' | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_branch() {
  jq -n \
  --arg uri "$1" \
  --arg branch "$2" '{
    source: {
      uri: $uri,
      branch: $branch
    }
  }' | ${resource_dir}/check | tee /dev/stderr
}

get_initial_ref() {
  local repo=$1

  git -C $repo rev-list HEAD | tail -n 1
}

check_uri_with_key() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      private_key: $(cat $2 | jq -s -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_key_and_passphrase() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      private_key: $(cat $2 | jq -s -R .),
      private_key_passphrase: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_credentials() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      username: $(echo $2 | jq -R .),
      password: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_submodule_credentials() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      username: $(echo $2 | jq -R .),
      password: $(echo $3 | jq -R .),
      submodule_credentials: [
        {
          host: $(echo $4 | jq -R .),
          username: $(echo $5 | jq -R .),
          password: $(echo $6 | jq -R .)
        }
      ]
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_credential_hosts() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      username: $(echo $2 | jq -R .),
      password: $(echo $3 | jq -R .),
      credential_hosts: $(echo "$4" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_ignoring() {
  local uri=$1

  shift

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      ignore_paths: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_paths() {
  local uri=$1

  shift

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      paths: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_paths_ignoring() {
  local uri=$1
  local paths=$2

  shift 2

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      paths: [$(echo $paths | jq -R .)],
      ignore_paths: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_from() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    version: {
      ref: $(echo $2 | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_version_depth() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      version_depth: $(echo $2 | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_filter_and_version_depth() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      version_depth: $(echo $2 | jq -R .),
      tag_filter: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_from_ignoring() {
  local uri=$1
  local ref=$2

  shift 2

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      ignore_paths: $(echo "$@" | jq -R '. | split(" ")')
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_from_paths_disable_ci_skip() {
  local uri=$1
  local ref=$2

  shift 2

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      paths: $(echo "$@" | jq -R '. | split(" ")'),
      disable_ci_skip: true
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_from_paths() {
  local uri=$1
  local ref=$2

  shift 2

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      paths: $(echo "$@" | jq -R '. | split(" ")')
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_from_paths_with_branch() {
  local uri=$1
  local branch=$2

  shift 2

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      paths: $(echo "$@" | jq -R '. | split(" ")'),
      branch: $(echo $branch | jq -R .),
      disable_ci_skip: true
    },
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_from_paths_ignoring() {
  local uri=$1
  local ref=$2
  local paths=$3

  shift 3

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      paths: [$(echo $paths | jq -R .)],
      ignore_paths: $(echo "$@" | jq -R '. | split(" ")')
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_filter() {
  local uri=$1
  local tag_filter=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_filter: $(echo "$tag_filter" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_and_path_filter() {
  local uri=$1
  local tag_filter=$2
  local tag_behaviour=$3

  shift 3

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_filter: $(echo "$tag_filter" | jq -R .),
      tag_behaviour: $(echo "$tag_behaviour" | jq -R .),
      paths: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_regex() {
  local uri=$1
  local tag_regex=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_regex: $(echo $tag_regex | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_filter_given_branch() {
  local uri=$1
  local tag_filter=$2
  local branch=$3
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_filter: $(echo $tag_filter | jq -R .),
      branch: $(echo $branch | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_regex_given_branch() {
  local uri=$1
  local tag_regex=$2
  local branch=$3
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_regex: $(echo $tag_regex | jq -R .),
      branch: $(echo $branch | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_filter_from() {
  local uri=$1
  local tag_filter=$2
  local ref=$3
  local version_depth=${4:-1}

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_filter: $(echo $tag_filter | jq -R .),
      version_depth: $(echo $version_depth | jq -R .)
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tag_regex_from() {
  local uri=$1
  local tag_regex=$2
  local ref=$3
  local version_depth=${4:-1}

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      tag_regex: $(echo $tag_regex | jq -R .),
      version_depth: $(echo $version_depth | jq -R )
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_config() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      git_config: [
        {
          name: \"core.pager\",
          value: \"true\"
        },
        {
          name: \"credential.helper\",
          value: \"!true long command with variables \$@\"
        }
      ]
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_disable_ci_skip() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      disable_ci_skip: true
    },
    version: {
      ref: $(echo $2 | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_key_and_ssh_agent() {
  local uri=$1
  local key=$2
  local agent=$3

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      private_key: $(cat $2 | jq -s -R .),
      forward_agent: $agent
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_key_and_private_key_user() {
  local uri=$1
  local key=$2
  local user=$3

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      private_key: $(cat $key | jq -s -R .),
      private_key_user: $(echo $user | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_filter() {
  local uri=$1
  local ref=$2
  local type=$3
  local value=$4
  local all_match=${5:-"false"}

  jq -n "{
    source: {
      uri: $(echo $uri| jq -R .),
      commit_filter: {
        $(echo $type | jq -R .): $(echo -en $value | jq -sR 'split("\n") | if type=="string" then [.]  else . end' ),
        $(echo $type"_all_match" | jq -R .): $(echo $all_match | jq -R .)

      }
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_filters() {
  local uri=$1
  local ref=$2
  local included=$3
  local excluded=$4

  jq -n "{
    source: {
      uri: $(echo $uri| jq -R .),
      commit_filter: {
        include: [
            $(echo $included | jq -R .)
        ],
        exclude: [
            $(echo $excluded | jq -R .)
        ]
      }
    },
    version: {
      ref: $(echo $ref | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_branches() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      version_type: \"branches\"
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_branches_from() {
  local uri=$1
  local prev_branches=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"branches\"
    },
    version: {
      branches: $(echo "$prev_branches" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_branch_filters() {
  local uri=$1
  shift
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"branches\",
      branch_filters: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_branch_regex() {
  local uri=$1
  local branch_regex=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"branches\",
      branch_regex: $(echo "$branch_regex" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_branch_filters_and_regex() {
  local uri=$1
  local branch_regex=$2
  shift 2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"branches\",
      branch_filters: $(echo "$@" | jq -R '. | split(" ")'),
      branch_regex: $(echo "$branch_regex" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      version_type: \"tags\"
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags_filter() {
  local uri=$1
  local tag_filter=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\",
      tag_filter: $(echo "$tag_filter" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags_filters() {
  local uri=$1
  shift
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\",
      tag_filters: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags_filter_and_filters() {
  local uri=$1
  local tag_filter=$2
  shift 2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\",
      tag_filter: $(echo "$tag_filter" | jq -R .),
      tag_filters: $(echo "$@" | jq -R '. | split(" ")')
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags_regex() {
  local uri=$1
  local tag_regex=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\",
      tag_regex: $(echo "$tag_regex" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags_sort() {
  local uri=$1
  local tag_sort=$2
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\",
      tag_sort: $(echo "$tag_sort" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

check_uri_with_tags_sort_from() {
  local uri=$1
  local tag_sort=$2
  local prev_tag=$3
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\",
      tag_sort: $(echo "$tag_sort" | jq -R .)
    },
    version: {
      tag: $(echo "$prev_tag" | jq -R .)
    }
  }" | ${resource_dir}/check | tee /dev/stderr
}

get_uri() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
    },
    params: {
      short_ref_format: \"test-%s\"
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_unknown_keys() {
  jq -n \
  --arg uri "$1" '{
    source: {
      uri: $uri,
    },
    params: {
      short_ref_format: "test-%s",
      unknown_key: "some-value",
      other_key: "another-value"
    }
  }' | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_disable_lfs() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
    },
    params: {
      short_ref_format: \"test-%s\",
      disable_git_lfs: \"true\"
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_branch() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .),
    },
    params: {
      short_ref_format: \"test-%s\"
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_with_override_branch() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      short_ref_format: \"test-%s\"
    },
    version: {
      branch: $(echo $2 | jq -R .),
      ref: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/in "$4" | tee /dev/stderr
}

get_uri_with_git_crypt_key() {
  local git_crypt_key_path=$(git_crypt_fixture_key_path)
  local git_crypt_key_base64_encoded=$(cat $git_crypt_key_path | base64)

  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      git_crypt_key: $(echo $git_crypt_key_base64_encoded | jq -R .)
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_at_depth() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      depth: $(echo $2 | jq -R .)
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_at_depth_at_ref() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      depth: $(echo $2 | jq -R .)
    },
    version: {
      ref: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/in "$4" | tee -a /dev/stderr
}

get_uri_with_submodules_at_depth() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      depth: $(echo $2 | jq -R .),
      submodules: [$(echo $3 | jq -R .)],
    }
  }" | ${resource_dir}/in "$4" | tee /dev/stderr
}

get_uri_with_submodules_all() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      depth: $(echo $2 | jq -R .),
      submodules: \"all\",
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_with_submodules_and_parameter_remote() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      depth: $(echo $2 | jq -R .),
      submodules: $(echo $3 | jq -R .),
      submodule_remote: $(echo $4 | jq -R .),
    }
  }" | ${resource_dir}/in "$5" | tee /dev/stderr
}

get_uri_with_submodules_and_parameter_recursive() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      depth: $(echo $2 | jq -R .),
      submodules: $(echo $3 | jq -R .),
      submodule_recursive: $(echo $4 | jq -R .),
    }
  }" | ${resource_dir}/in "$5" | tee /dev/stderr
}

get_uri_at_ref() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    version: {
      ref: $(echo $2 | jq -R .)
    },
    params: {
      short_ref_format: \"test-%s\"
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_at_branch() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .)
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_at_branch_without_fetch_tags() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .)
    },
    params: {
      fetch_tags: \"false\"
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_at_branch_with_fetch_tags() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .)
    },
    params: {
      fetch_tags: \"true\"
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

get_uri_at_branch_with_ref() {
    jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .)
    },
    version: {
      ref: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/in "$4" | tee /dev/stderr
}

get_uri_at_branch_with_search_remote_refs() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .),
      search_remote_refs: true
    },
    version: {
      ref: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/in "$4" | tee /dev/stderr
}

get_uri_with_config() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      git_config: [
        {
          name: \"core.pager\",
          value: \"true\"
        },
        {
          name: \"credential.helper\",
          value: \"!true long command with variables \$@\"
        }
      ]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_verification_key() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      commit_verification_keys: [\"$(cat ${test_dir}/gpg/public.key)\"]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
  exit_code=$?
  delete_public_key
  return ${exit_code}
}

get_uri_with_verification_key_and_tag_filter() {
  local uri=$1
  local dest=$2
  local tag_filter=$3
  local version=$4
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      commit_verification_keys: [\"$(cat ${test_dir}/gpg/public.key)\"],
      tag_filter: $(echo $tag_filter | jq -R .)
    },
    version: {
      ref: $(echo $version | jq -R .)
    }
  }" | ${resource_dir}/in "$dest" | tee /dev/stderr
  exit_code=$?
  delete_public_key
  return ${exit_code}
}

get_uri_with_verification_key_and_tag_regex() {
  local uri=$1
  local dest=$2
  local tag_regex=$3
  local version=$4
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      commit_verification_keys: [\"$(cat ${test_dir}/gpg/public.key)\"],
      tag_regex: $(echo $tag_regex | jq -R .)
    },
    version: {
      ref: $(echo $version | jq -R .)
    }
  }" | ${resource_dir}/in "$dest" | tee /dev/stderr
  exit_code=$?
  delete_public_key
  return ${exit_code}
}

get_uri_with_invalid_verification_key() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      commit_verification_keys: [\"abcd\"]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_unknown_verification_key() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      commit_verification_keys: [\"$(cat ${test_dir}/gpg/unknown_public.key)\"]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
  exit_code=$?
  delete_public_key
  return ${exit_code}
}

get_uri_when_using_keyserver() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      commit_verification_key_ids: [\"A3E20CD6371D49E244B0730D1CDD25AEB0F5F8EF\"]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
  exit_code=$?
  delete_public_key
  return ${exit_code}
}

get_uri_when_using_keyserver_and_bogus_key() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      commit_verification_key_ids: [\"abcd\"]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_when_using_keyserver_and_unknown_key() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      commit_verification_key_ids: [\"24C51CCE1AB7B2EFEF72B9A48EAB0B8DEE26E5FD\"]
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_clean_tags() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      clean_tags: $(echo $3 | jq -R .),
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_custom_timestamp() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
    },
    params: {
      timestamp_format: \"$3\"
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_sparse() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      sparse_paths: $(echo "$@" | jq -R '. | split(" ")')
    },
    params: {
      short_ref_format: \"test-%s\"
    }
  }" | ${resource_dir}/in "$2" | tee /dev/stderr
}

get_uri_with_fetch_branches() {
  local uri=$1
  local fetch_branches=$2
  local dest=$3
  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .)
    },
    params: {
      fetch: $(echo $fetch_branches | jq -R 'split(" ")')
    }
  }" | ${resource_dir}/in "$dest" | tee /dev/stderr
}

get_branches() {
  local uri=$1
  local branches=$2
  local dest=$3

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"branches\"
    },
    version: {
      branches: $(echo $branches | jq -R .)
    }
  }" | ${resource_dir}/in "$dest" | tee /dev/stderr
}

get_tags() {
  local uri=$1
  local tag=$2
  local dest=$3

  jq -n "{
    source: {
      uri: $(echo $uri | jq -R .),
      version_type: \"tags\"
    },
    version: {
      tag: $(echo $tag | jq -R .)
    }
  }" | ${resource_dir}/in "$dest" | tee /dev/stderr
}

get_uri_with_all_branches() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: $(echo $2 | jq -R .),
    },
    params: {
      all_branches: \"true\"
    }
  }" | ${resource_dir}/in "$3" | tee /dev/stderr
}

put_uri() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_unknown_keys() {
  jq -n \
  --arg uri "$1" \
  --arg repo "$3" '{
    source: {
      uri: $uri,
      branch: "master"
    },
    params: {
      repository: $repo,
      unknown_key: "some-value",
      other_key: "another-value"
    }
  }' | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_branch() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .)
    },
    params: {
      repository: $(echo $3 | jq -R .),
      branch: $(echo $4 | jq -R .),
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_force() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      force: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_only_tag() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
    },
    params: {
      repository: $(echo $3 | jq -R .),
      only_tag: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_only_tag_with_force() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      only_tag: true,
      force: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      rebase: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_merge() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      merge: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_merge_returning_unmerged() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      merge: true,
      returning: \"unmerged\"
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_merge_and_rebase() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      merge: true,
      rebase: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_tag() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      tag: $(echo $3 | jq -R .),
      repository: $(echo $4 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_tag_and_prefix() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      tag: $(echo $3 | jq -R .),
      tag_prefix: $(echo $4 | jq -R .),
      repository: $(echo $5 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_tag_and_annotation() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      tag: $(echo $3 | jq -R .),
      annotate: $(echo $4 | jq -R .),
      repository: $(echo $5 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase_with_tag() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      tag: $(echo $3 | jq -R .),
      repository: $(echo $4 | jq -R .),
      rebase: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase_with_tag_and_prefix() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      tag: $(echo $3 | jq -R .),
      tag_prefix: $(echo $4 | jq -R .),
      repository: $(echo $5 | jq -R .),
      rebase: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase_strategy_option() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      rebase: true,
      rebase_strategy_option: $(echo $4 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase_multiple_options_string() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      rebase: true,
      rebase_strategy_option: \"theirs ignore-space-change\"
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase_multiple_options_array() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      rebase: true,
      rebase_strategy_option: [\"theirs\", \"ignore-space-change\"]
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_notes() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      notes: $(echo $3 | jq -R .),
      repository: $(echo $4 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_rebase_with_notes() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      notes: $(echo $3 | jq -R .),
      repository: $(echo $4 | jq -R .),
      rebase: true
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_config() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\",
      git_config: [
        {
          name: \"core.pager\",
          value: \"true\"
        },
        {
          name: \"credential.helper\",
          value: \"!true long command with variables \$@\"
        }
      ]
    },
    params: {
      repository: $(echo $3 | jq -R .)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_refs_prefix() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      refs_prefix: $(echo $4 | jq -R .),
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

put_uri_with_push_options() {
  jq -n "{
    source: {
      uri: $(echo $1 | jq -R .),
      branch: \"master\"
    },
    params: {
      repository: $(echo $3 | jq -R .),
      push_options: $(echo $4)
    }
  }" | ${resource_dir}/out "$2" | tee /dev/stderr
}

get_github_app_private_key() {
    local key="${TMPDIR}/github_app_key"
    if [[ ! -e "$key" ]]; then
        ssh-keygen -f "${key}" -m PEM -t rsa -b 2048 -q -N ""
    fi
    cat "$key"
}

get_github_app_private_key_json() {
    jq -Rs . <<< "$(get_github_app_private_key)"
}

assert_github_app_curl_request() {
    local method=$1 url=$2 jwt=$3 version=$4
    shift 4
    test -f "${9}" || return 1
    local expected=(--max-time 30 --retry 3 --silent --show-error --fail-with-body
      --output "${9}" --write-out '%{http_code}' -X "$method"
      -H "Accept: application/vnd.github+json"
      -H "X-GitHub-Api-Version: $version"
      -H "Authorization: Bearer $jwt" "$url")
    test "$#" -eq "${#expected[@]}" || return 1
    local arg
    for arg in "${expected[@]}"; do
      test "$1" = "$arg" || return 1
      shift
    done
}

assert_git_credentials() {
    local credentials
    credentials=$(printf 'url=%s\n\n' "$1" | GIT_TERMINAL_PROMPT=0 git credential fill) || return 1
    test "$(sed -n 's/^username=//p' <<< "$credentials")" = "$2" || return 1
    test "$(sed -n 's/^password=//p' <<< "$credentials")" = "$3"
}

mock_github_app_curl_response() {
    local body=$1 status=$2
    shift 2
    printf '%s' "$body" > "${9}"
    printf '%s' "$status"
}

assert_github_app_authentication_stops_entrypoint() (
    local entrypoint=$1
    local failure=${2:-api}
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    local input
    input=$(jq -n --arg key "$(get_github_app_private_key)" '{source: {
      uri: "https://github.tools.sap/org/repo.git",
      branch: "main",
      github_app_id: "123",
      github_app_private_key: $key,
      github_app_org: "org",
      github_api_version: "2022-11-28"
    }, version: {ref: "mock-ref"}, params: {repository: "repo"}}')
    [[ $entrypoint != check ]] || input=$(jq 'del(.params, .version)' <<< "$input")
    [[ $entrypoint != in ]] || input=$(jq 'del(.params)' <<< "$input")
    if [[ $failure == incomplete ]]; then
      input=$(jq 'del(.source.github_app_private_key) |
        .source.username = "pat-user" | .source.password = "secret-pat"' <<< "$input")
    fi
    rm -f "$TMPDIR/api-called" "$TMPDIR/git-operation-called"

    curl() {
      touch "$TMPDIR/api-called"
      mock_github_app_curl_response '{"message":"secret-response-body"}' 401 "$@"
      echo "secret-curl-diagnostic" >&2
      return 22
    }
    git() {
      if [[ $1 == config ]]; then
        command git "$@"
      else
        touch "$TMPDIR/git-operation-called"
        return 1
      fi
    }
    export -f curl git mock_github_app_curl_response

    if bash "$resource_dir/$entrypoint" "$TMPDIR/destination" <<< "$input" \
      > "$TMPDIR/output" 2> "$TMPDIR/error"; then
      echo "entrypoint should fail on App authentication failure" >&2
      return 1
    fi
    if [[ $failure == incomplete ]]; then
      test ! -e "$TMPDIR/api-called"
      grep -q 'GitHub App credentials require' "$TMPDIR/error"
      test ! -e "$HOME/.netrc"
    else
      test -e "$TMPDIR/api-called"
      grep -q 'HTTP 401' "$TMPDIR/error"
    fi
    test ! -e "$TMPDIR/git-operation-called"
    test ! -s "$TMPDIR/output"
    ! grep -q 'secret-' "$TMPDIR/error"
    test -z "$(command git config --global --get-regexp '^credential\.' || true)"
)
