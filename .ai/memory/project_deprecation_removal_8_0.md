---
name: project_deprecation_removal_8_0
description: Decided 2026-12-15 to remove every API that DEPRECATIONS.md targets for 8.0.0, ship it as 8.0.0-dev.7, then cut stable 8.0.0
type: project
---

On 2026-12-15 the user decided to remove all deprecated APIs before stable 8.0.0, as `docs/DEPRECATIONS.md` promises (33 table rows, 99 `@Deprecated(` annotations in `packages/*/lib` at the time). None are to be deferred to 9.0.0.

**Release order:** bump `version.config` to `8.0.0-dev.7` through `ispect_tool` (8.0.0-dev.6 is already on pub.dev), land the removal with a Breaking Changes section in root `CHANGELOG.md`, publish dev.7, then release stable 8.0.0 as a separate step. Stable users move from 7.2.0, so the 8.0.0 notes must cover the 7.3.0-dev and 8.0.0-dev changes.

**Branch:** `refactor/remove-8-0-deprecations`, cut from `main` at `4e087b6a`. The removal is release work, so it goes through the PR flow in [[release-merge-gate]], not a direct push to `main`. Fold the `8.0.0-dev.7` bump into the same PR.

**Execution plan (ratified 2026-12-15; start without a further approval round):** one commit per package group, in dependency order: `ispectify` → `ispectify_dio`/`http`/`ws` → `ispectify_db`/`bloc`/`riverpod` (including the DB examples) → `ispect_layout` → `ispect` → docs (move every row to "Already removed" in DEPRECATIONS.md, fix `docs/COMPATIBILITY.md:30`). Some `deprecated_member_use` ignores in `ispect_layout` suppress deprecated Flutter APIs, not ISpect ones, so they stay.

**State on 2026-12-15:** every removal, the `8.0.0-dev.7` bump, the CHANGELOG section and the DEPRECATIONS.md move are committed on the branch; no `@Deprecated` is left in `packages/*/lib`, and `publish --dry-run` passes for all 10 packages. Nothing is pushed yet (`4e087b6a` on `main` is unpushed too). Next: push, PR, Sourcery threads, merge, `publish --auto`, each only on the user's OK. `docs/COMPATIBILITY.md:30` ("in prerelease as `8.0.0-dev.N`", 7.x as the stable channel) stays true for dev.7 and changes with the stable 8.0.0 cut. `ispect_tool publish` formats the repo and then demands a clean tree, so format drift in committed files fails the dry run; stash `.ai/.sync-manifest` around it if that file is dirty.

Other release leftovers that do not block the release: five open dependabot PRs (#107, #108, #117, #118, #127), and the open Phase 3 and 4 work in `docs/plans/2026-08-03-diagnostics-egress-cost.md`. See [[release-merge-gate]] and [[project-changelog-propagation]].
