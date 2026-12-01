#!/bin/bash

set -e

$(dirname $0)/image.sh
$(dirname $0)/check.sh
$(dirname $0)/check_branches.sh
$(dirname $0)/check_tags.sh
$(dirname $0)/get_branches.sh
$(dirname $0)/get_tags.sh
$(dirname $0)/common.sh
$(dirname $0)/github_app_submodules.sh
$(dirname $0)/get.sh
$(dirname $0)/put.sh
$(dirname $0)/lfs.sh

echo -e '\e[32mall tests passed!\e[0m'
