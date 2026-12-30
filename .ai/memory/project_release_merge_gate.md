---
name: release-merge-gate
description: ISpect main ruleset blocks merge until every PR review thread is resolved; Sourcery opens threads on release PRs; release flow is PR → green CI → merge commit → publish --auto from main
metadata:
  node_type: memory
  type: project
  originSessionId: bec350f1-9f26-48ce-b974-28276bdfd136
  modified: 2026-11-07T13:03:09.345Z
---

The `main` ruleset on yelmuratoff/ispect needs 0 approvals but has `required_review_thread_resolution: true`. Sourcery reviews every PR and leaves unresolved threads, so `gh pr merge --merge` fails with "base branch policy prohibits the merge" even when all checks are green. Check `reviewThreads` via `gh api graphql` and verify each finding. Answer and resolve threads only with the user's explicit OK, since auto mode classifies thread replies as external writes. Never use `--admin`.

**Why:** 7.3.0-dev.5 (PR #114, 2026-11-07) hit this after CI was green; both Sourcery findings were non-blocking after verification.

**How to apply:** Release flow is: branch → `ispect_tool` checks + `publish --dry-run` → push (needs explicit user OK) → PR → `gh pr checks --watch` → resolve threads → `gh pr merge --merge` → `git switch main && git pull --ff-only` → `publish --auto`. `publish` formats the repo and then demands a clean tree, so format drift in committed files fails the dry run; stash `.ai/.sync-manifest` around it if that file is dirty. See [[project-changelog-propagation]] and [[dual-sdk-verification]].
