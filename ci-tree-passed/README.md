# ci-tree-passed

A composite action for the CI of several repos: on a push to main, it says
whether the workflow already passed on that very tree, so a merge whose pull
request was green checks nothing twice. A merge onto a main that had moved has a
new tree, and is checked.

```yaml
    permissions:
      contents: read
      actions: read # ci-tree-passed reads the workflow's runs
    steps:
      - id: tree
        uses: FunDrivenDev/.github/ci-tree-passed@<the release's commit> # v0.3.0
      - if: steps.tree.outputs.passed != 'true'
        uses: actions/checkout@…
```

- Each later step of the checks carries the `if:`. The job still ends green, so a
  release or a deploy that `needs` it goes on.
- Any other event (a pull request, a run by hand, a schedule) answers `false`: it
  always checks.
- It reads the last 100 successful runs. When the API does not answer, it warns
  and answers `false`.

`just test` runs `test.sh`. It is released with `just-helpers`, by the same tag
(`just release vX.Y.Z`).
