#!/usr/bin/env bash
# Usage: lint.sh <scope>. Lints the files in scope without changing them:
# Markdown (rumdl), spelling (typos), the shell scripts (shellcheck), the workflows
# (actionlint), and every SVG must parse (python); then the mise setup, whatever the
# scope (fundrivenOS rules/ci/mise.md).
set -euo pipefail

scope=$1
just-helpers/just-helpers files "$scope" >/dev/null # refuses an unknown scope
mapfile -t md < <(just-helpers/just-helpers files "$scope" '\.md$')
mapfile -t svg < <(just-helpers/just-helpers files "$scope" '\.svg$')
mapfile -t sh < <(just-helpers/just-helpers files "$scope" '(^just-helpers/just-helpers|\.sh)$')
mapfile -t workflows < <(just-helpers/just-helpers files "$scope" '^\.github/workflows/.*\.ya?ml$')
mapfile -t all < <(just-helpers/just-helpers files "$scope")

if (( ${#md[@]} )); then rumdl check "${md[@]}"; fi
if (( ${#all[@]} )); then typos --force-exclude "${all[@]}"; fi
if (( ${#sh[@]} )); then shellcheck "${sh[@]}"; fi
if (( ${#workflows[@]} )); then actionlint "${workflows[@]}"; fi
for f in "${svg[@]}"; do
    python3 -c 'import sys, xml.etree.ElementTree as x; x.parse(sys.argv[1])' "$f" 2>/dev/null || {
        echo "$f: not well-formed XML" >&2
        exit 1
    }
done
just-helpers/just-helpers check-mise
