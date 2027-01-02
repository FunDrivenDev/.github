# FunDrivenDev/.github for agents

## Layout

| Path | Holds |
| --- | --- |
| `profile/README.md` | the README shown on <https://github.com/FunDrivenDev> |
| `assets/` | the images it references (SVG, dark and light variants) |
| `logos/` | the org avatar: `fdd.svg`, and `fdd.png` uploaded by hand |
| `just-helpers/` | `just-helpers`, the script other repos pin as a mise tool, its tests and its `README.md` |
| `ci-tree-passed/` | the composite action other repos' CI pins by commit, its script, tests and `README.md` |
| `install-factory/` | the composite action that puts factory on a Linux job's PATH, its script, tests and `README.md` |
| `design/images.py` | draws every SVG above; `just images` reruns it and the PNG |

## Writing here

- The profile README renders on github.com: Markdown and GitHub's allowed HTML
  only, no CSS or scripts. Images are local SVGs referenced by relative path,
  with `<picture>` dark and light variants where colors matter.
- An SVG holds no script, external font or external image; its animations
  respect `prefers-reduced-motion`.
- Nothing private: no server names, IPs, personal paths or clients.
- `just-helpers/just-helpers` runs in every repo that pins it: a command keeps its arguments, its
  output and its exit status, or its commit is a breaking one (`feat(just-helpers)!: …`),
  which bumps the major. It stays free of what only bash 4 has.

## Release

A merge delivers this repo. One that changed `just-helpers/just-helpers` or an
action is then released by the session that merged it: `just release publish`, with no
version. `factory change release` computes it from every commit since the last tag
(`just release next` prints it): a breaking change a major, a `feat` a minor, any
other commit a patch. It runs `just test`, tags main's head and attaches
`just-helpers`, unchanged, as the release's one file (`release.toml`). The tag versions
the actions too, which other repos pin by its commit.

The repo is public: CI (`.github/workflows/ci.yml`) runs on GitHub-hosted runners,
never on the Mac Studio's.

Checks: `just check && just audit`
