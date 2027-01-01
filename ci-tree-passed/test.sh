#!/usr/bin/env bash
# Usage: test.sh. Tests tree-passed.sh against a fake gh.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat >"$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "$*" >>"$CALLS"
[[ $ANSWER != fail ]] || exit 1
printf '%s\n' "$ANSWER"
GH
chmod +x "$tmp/bin/gh"
export PATH=$tmp/bin:$PATH CALLS=$tmp/calls GITHUB_OUTPUT=$tmp/output
export GITHUB_REPOSITORY=o/r GITHUB_WORKFLOW_REF=o/r/.github/workflows/checks.yml@refs/heads/main

failures=0
# expect <case> <expected output> <expected gh calls> <TREE> <gh's answer, or fail>
expect() {
    : >"$CALLS"
    : >"$GITHUB_OUTPUT"
    local got
    got=$(TREE=$4 ANSWER=$5 "$here/tree-passed.sh" >/dev/null && cat "$GITHUB_OUTPUT") || got="exit $?"
    got+=" calls=$(wc -l <"$CALLS" | tr -d ' ')"
    if [[ $got == "$2 calls=$3" ]]; then
        echo "ok   ci-tree-passed: $1"
    else
        echo "FAIL ci-tree-passed: $1: expected [$2 calls=$3], got [$got]"
        failures=$((failures + 1))
    fi
}

expect "a tree that passed" passed=true 1 aaa $'bbb\naaa'
expect "a new tree" passed=false 1 aaa $'bbb\nccc'
expect "part of a hash is no match" passed=false 1 aaa aaab
expect "no run yet" passed=false 1 aaa ""
expect "no tree: another event than a push" passed=false 0 "" aaa
expect "an API that fails" passed=false 1 aaa fail

: >"$CALLS"
TREE=aaa ANSWER=aaa "$here/tree-passed.sh" >/dev/null
grep -q 'repos/o/r/actions/workflows/checks.yml/runs?status=success' "$CALLS" || {
    echo "FAIL ci-tree-passed: it reads the runs of another workflow: $(cat "$CALLS")"
    failures=$((failures + 1))
}
exit $((failures > 0))
