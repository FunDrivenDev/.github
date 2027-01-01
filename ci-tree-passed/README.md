# ci-tree-passed

A composite action for the CI of several repos: on a push to main, it says
whether the workflow already passed on that very tree, on a branch that held main's previous
head, so a merge whose pull request was up to date and green checks nothing twice.
A merge of a branch behind main is checked.

```yaml
    permissions:
      contents: read
      actions: read # ci-tree-passed reads the workflow's runs
    steps:
      - id: tree
        uses: FunDrivenDev/.github/ci-tree-passed@<the release's commit> # v0.4.0
      - if: steps.tree.outputs.passed != 'true'
        uses: actions/checkout@…
```

- Each later step of the checks carries the `if:`. The job still ends green, so a
  release or a deploy that `needs` it goes on.
- Only for a workflow whose every successful run checks everything. One that skips
  checks by the files changed would let a docs-only PR turn a red main green:
  drop its path filter first.
- The tree alone would not do: gitleaks reads the history, and main can come back
  to an older tree (a secret, then its revert). A run counts only when its head
  commit contains main's previous head, so it read the same history and merged to
  the same tree.
- Any other event (a pull request, a run by hand, a schedule) answers `false`: it
  always checks.
- It reads the last 100 successful runs. When the API does not answer, it warns
  and answers `false`.

`just test` runs `test.sh`. It is released with `just-helpers`, by the same tag
(`just release vX.Y.Z`).
