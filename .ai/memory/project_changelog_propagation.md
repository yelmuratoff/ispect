---
name: project-changelog-propagation
description: "Before adding a changelog entry, check whether VERSION is already released; package changelogs are byte copies of root, propagate with --full-copy"
metadata:
  node_type: memory
  type: project
  originSessionId: f4035cc5-91aa-4719-896e-89aa5dc31026
  modified: 2026-11-07T09:06:19.315Z
---

- `VERSION` in `version.config` can already be published (7.0.0 shipped on 2026-09-24). Before writing a changelog entry, confirm the current section is unreleased; if it shipped, ask which next version to open (user chose `7.1.0-dev.1` via `ispect_tool version bump 7.1.0-dev.1`).
- All `packages/*/CHANGELOG.md` are byte-identical copies of root `CHANGELOG.md`. `ispect_tool changelog --version X` appends the section at the END of each package file (wrong for newest-first order). Use `ispect_tool changelog --full-copy --yes` after confirming the committed blobs are identical (`git rev-parse HEAD:<file>` across all 10).
- A version bump also drifts READMEs and `llms.txt`; regenerate with `ispect_tool readme` and `ispect_tool llms`.
- Dev releases share one cumulative `## X.Y.Z-dev.N` section; `ispect_tool version bump` does NOT rename that header or rebuild READMEs. After bumping, rename the header by hand, then run `changelog --version <new> --full-copy --yes`, `readme`, `llms` (a correct bump commit is 39 files, +87/-87). Fix commits carry their own changelog line plus full-copy propagation.
- Before "releasing" a dev version, run `ispect_tool check-published`: on 2026-11-07 the user asked to release 7.3.0-dev.3 that was already on pub.dev; the fixes shipped as dev.4.

**Why:** I once added a fix under the already-released 7.0.0 section, and the `--version` propagation misplaced the entry.

**How to apply:** Run the version check before any changelog edit, and use full-copy propagation. Related: [[feedback_changelog_style]].
