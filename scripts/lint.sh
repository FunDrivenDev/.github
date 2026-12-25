#!/usr/bin/env bash
# Usage: lint.sh <scope>. Lints the files in scope without changing them:
# Markdown (rumdl), spelling (typos), the shell scripts (shellcheck), and every SVG
# must parse (xmllint); then the mise setup, whatever the scope (scripts/check-mise.sh, fundrivenOS rules/ci/mise.md).
set -euo pipefail

scope=$1
just-helpers/just-helpers files "$scope" >/dev/null # refuses an unknown scope
mapfile -t md < <(just-helpers/just-helpers files "$scope" '\.md$')
mapfile -t svg < <(just-helpers/just-helpers files "$scope" '\.svg$')
mapfile -t sh < <(just-helpers/just-helpers files "$scope" '(^just-helpers/just-helpers|\.sh)$')
mapfile -t all < <(just-helpers/just-helpers files "$scope")

if (( ${#md[@]} )); then rumdl check "${md[@]}"; fi
if (( ${#all[@]} )); then typos --force-exclude "${all[@]}"; fi
if (( ${#sh[@]} )); then shellcheck "${sh[@]}"; fi
if (( ${#svg[@]} )); then xmllint --noout "${svg[@]}"; fi
scripts/check-mise.sh
