#!/usr/bin/env bash
# Usage: lint.sh <scope>. Lints the files in scope without changing them:
# Markdown (rumdl), spelling (typos), the shell scripts (shellcheck), and every SVG
# must parse (xmllint); then the mise setup, whatever the scope (scripts/check-mise.sh, fundrivenOS rules/ci/mise.md).
set -euo pipefail

scope=$1
kit/kit files "$scope" >/dev/null # refuses an unknown scope
mapfile -t md < <(kit/kit files "$scope" '\.md$')
mapfile -t svg < <(kit/kit files "$scope" '\.svg$')
mapfile -t sh < <(kit/kit files "$scope" '(^kit/kit|\.sh)$')
mapfile -t all < <(kit/kit files "$scope")

if (( ${#md[@]} )); then rumdl check "${md[@]}"; fi
if (( ${#all[@]} )); then typos --force-exclude "${all[@]}"; fi
if (( ${#sh[@]} )); then shellcheck "${sh[@]}"; fi
if (( ${#svg[@]} )); then xmllint --noout "${svg[@]}"; fi
scripts/check-mise.sh
