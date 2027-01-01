#!/usr/bin/env bash
# The step of action.yml: writes passed=true to GITHUB_OUTPUT when one of the last
# 100 successful runs of the running workflow had TREE, a git tree's hash, as its
# head commit's. A run whose jobs were all skipped is not successful: its
# conclusion is skipped. No TREE, or an API that does not answer, gives
# passed=false: the checks then run.
set -euo pipefail

passed=false
if [[ -n ${TREE:-} ]]; then
    # owner/repo/.github/workflows/ci.yml@refs/heads/main -> ci.yml
    workflow=${GITHUB_WORKFLOW_REF%%@*}
    workflow=${workflow##*/}
    if trees=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs?status=success&per_page=100" \
        --jq '.workflow_runs[].head_commit.tree_id'); then
        if grep -Fxq -- "$TREE" <<<"$trees"; then passed=true; fi
    else
        echo "::warning::The runs of $workflow could not be read: the checks run."
    fi
fi
echo "passed=$passed" >>"$GITHUB_OUTPUT"
if [[ $passed == true ]]; then echo "Tree $TREE already passed $workflow: nothing to check again."; fi
