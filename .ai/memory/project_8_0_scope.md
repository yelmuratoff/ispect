---
name: project-8-0-scope
description: 8.0.0 (M1-M6) is in main since 2026-12-30 but not on pub.dev; publishing waits for the maintainer, and 7.x gets no more fixes
type: project
---

On 2026-12-27 the maintainer decided:

- Every milestone in `docs/plans/2026-12-27-development-plan.md` (M1-M6) goes into 8.0.0. Milestones can go out as `8.0.0-dev.N`; stable is cut last.
- 7.x gets no fixes after 8.0.0.
- Match what other toolkits have and do each part better, with no needless dependencies.

**Why:** the maintainer wants one complete major release instead of features spread over minors.

**How to apply:** do not propose a 7.x backport. The plan's checkboxes show what is done. M1-M6 and the stable cut (PR #149, `a1d90181`) are in `main` since 2026-12-30. The maintainer chose not to publish yet, so `ispect_tool publish --auto` needs an explicit request. Open UI findings are in [[project-ux-audit-8-0]].
