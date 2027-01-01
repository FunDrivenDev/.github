#!/usr/bin/env bash
# The step of action.yml: writes passed=true to GITHUB_OUTPUT when one of the last
# 100 successful runs of the running workflow stands for the commit just pushed: its
# head commit has TREE, the pushed commit's tree, and already held every other commit
# of the branch. The second condition is for what a tree does not show: a check of the
# history (gitleaks), and main coming back to an older tree. A run whose jobs were all
# skipped is not successful: its conclusion is skipped. No TREE, or an API that does
# not answer, gives passed=false: the checks then run.
set -euo pipefail

passed=false
if [[ -n ${TREE:-} ]]; then
    # owner/repo/.github/workflows/ci.yml@refs/heads/main -> ci.yml
    workflow=${GITHUB_WORKFLOW_REF%%@*}
    workflow=${workflow##*/}
    if runs=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs?status=success&per_page=100" \
        --jq '.workflow_runs[] | "\(.head_commit.tree_id) \(.head_sha)"'); then
        while read -r tree head; do
            [[ $tree == "$TREE" ]] || continue
            # The commits the run's head lacks: the squash or merge commit alone, or none. A
            # head GitHub no longer knows is no match.
            new=$(gh api "repos/$GITHUB_REPOSITORY/compare/$head...$GITHUB_SHA" --jq .ahead_by) || continue
            if [[ $new == [01] ]]; then
                passed=true
                break
            fi
        done <<<"$runs"
    else
        echo "::warning::The runs of $workflow could not be read: the checks run."
    fi
fi
echo "passed=$passed" >>"$GITHUB_OUTPUT"
if [[ $passed == true ]]; then echo "Tree $TREE already passed $workflow on $head: nothing to check again."; fi
