#!/usr/bin/env bash
# Usage: fmt.sh <scope>. Formats the Markdown files in scope.
set -euo pipefail

just-helpers/just-helpers files "$1" >/dev/null # refuses an unknown scope
mapfile -t md < <(just-helpers/just-helpers files "$1" '\.md$')
if ((${#md[@]})); then rumdl fmt "${md[@]}"; fi
