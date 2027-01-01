#!/usr/bin/env bash
# Usage: test.sh <scope>. Tests the actions, then just-helpers/just-helpers, each when one of
# its files is in scope; just-helpers with the PATH's bash and with /bin/bash, 3.2 on macOS:
# it runs on whichever bash a machine has first.
set -euo pipefail

# An assignment, so that a just-helpers that cannot run fails the test.
in_scope=$(just-helpers/just-helpers files "$1" '^(ci-tree-passed|scripts)/')
if [[ -n $in_scope ]]; then ci-tree-passed/test.sh; fi
in_scope=$(just-helpers/just-helpers files "$1" '^(install-factory|scripts)/')
if [[ -n $in_scope ]]; then install-factory/test.sh; fi
in_scope=$(just-helpers/just-helpers files "$1" '^(just-helpers|scripts)/')
[[ -n $in_scope ]] || exit 0
just-helpers/test.sh bash
just-helpers/test.sh /bin/bash
