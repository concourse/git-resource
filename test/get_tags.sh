#!/bin/bash

set -e

source $(dirname $0)/helpers.sh

it_clones_the_repo_at_the_given_tag() {
    local repo=$(init_repo)
    make_commit $repo >/dev/null
    make_annotated_tag $repo v1 "tag v1" >/dev/null
    local tag_ref=$(git -C $repo rev-parse v1^{commit})

    local dest=$TMPDIR/destination

    get_tags $repo v1 $dest | jq -e '.version.tag == "v1"'

    ! git -C $dest symbolic-ref -q HEAD

    test "$(git -C $dest rev-parse HEAD)" = "$tag_ref"
}

it_saves_the_tag_metadata() {
    local repo=$(init_repo)
    make_commit $repo >/dev/null
    make_annotated_tag $repo v1 "tag v1" >/dev/null

    local dest=$TMPDIR/destination

    get_tags $repo v1 $dest

    jq -e 'any(.name == "tag" and .value == "v1")' < $dest/.git/metadata.json
}

init_repo_with_tag_on_5_commits() {
    local repo=$(init_repo)
    for i in 1 2 3 4 5; do
        make_commit $repo >/dev/null
    done
    make_annotated_tag $repo v1 "tag v1" >/dev/null
    echo $repo
}

it_defaults_to_a_depth_of_1_for_backwards_compatibility() {
    local repo=$(init_repo_with_tag_on_5_commits)
    local tag_ref=$(git -C $repo rev-parse v1^{commit})
    local dest=$TMPDIR/destination

    get_tags "file://$repo" v1 $dest | jq -e '.version.tag == "v1"'

    test "$(git -C $dest rev-parse HEAD)" = "$tag_ref"
    test "$(git -C $dest rev-list --count HEAD)" = 1
    test -e $dest/.git/shallow
}

it_honors_a_positive_depth() {
    local repo=$(init_repo_with_tag_on_5_commits)
    local tag_ref=$(git -C $repo rev-parse v1^{commit})
    local dest=$TMPDIR/destination

    get_tags_at_depth "file://$repo" v1 3 $dest | jq -e '.version.tag == "v1"'

    test "$(git -C $dest rev-parse HEAD)" = "$tag_ref"
    test "$(git -C $dest rev-list --count HEAD)" = 3
    test -e $dest/.git/shallow
}

it_accepts_depth_as_a_string() {
    local repo=$(init_repo_with_tag_on_5_commits)
    local dest=$TMPDIR/destination

    get_tags_at_depth "file://$repo" v1 '"2"' $dest >/dev/null

    test "$(git -C $dest rev-list --count HEAD)" = 2
}

it_clones_full_history_when_depth_is_0() {
    local repo=$(init_repo_with_tag_on_5_commits)
    local tag_ref=$(git -C $repo rev-parse v1^{commit})
    local total=$(git -C $repo rev-list --count v1)
    local dest=$TMPDIR/destination

    get_tags_at_depth "file://$repo" v1 0 $dest | jq -e '.version.tag == "v1"'

    test "$(git -C $dest rev-parse HEAD)" = "$tag_ref"
    test "$(git -C $dest rev-list --count HEAD)" = "$total"
    test ! -e $dest/.git/shallow
}

it_still_checks_out_a_detached_head_with_depth() {
    local repo=$(init_repo_with_tag_on_5_commits)
    local dest=$TMPDIR/destination

    get_tags_at_depth "file://$repo" v1 0 $dest >/dev/null

    ! git -C $dest symbolic-ref -q HEAD
}

run it_clones_the_repo_at_the_given_tag
run it_saves_the_tag_metadata
run it_defaults_to_a_depth_of_1_for_backwards_compatibility
run it_honors_a_positive_depth
run it_accepts_depth_as_a_string
run it_clones_full_history_when_depth_is_0
run it_still_checks_out_a_detached_head_with_depth