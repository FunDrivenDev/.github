#!/usr/bin/env bash
# Usage: test.sh <scope>. Tests kit/kit when a file of the kit is in scope, with
# the PATH's bash and with /bin/bash, 3.2 on macOS: the kit runs on whichever
# bash a machine has first.
set -euo pipefail

# An assignment, so that a kit that fails to run fails the test.
in_scope=$(kit/kit files "$1" '^(kit|scripts)/')
[[ -n $in_scope ]] || exit 0
kit/test.sh bash
kit/test.sh /bin/bash
