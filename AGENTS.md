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
  output and its exit status, or the release bumps the major. It stays free of
  what only bash 4 has.

The repo is public: CI (`.github/workflows/ci.yml`) runs on GitHub-hosted runners,
never on the Mac Studio's.

Checks: `just check && just audit`
