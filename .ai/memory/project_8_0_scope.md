---
name: project-8-0-scope
description: Decided 2026-12-27 to ship the whole development plan (M1-M6) as stable 8.0.0 and stop supporting 7.x after it
type: project
---

On 2026-12-27 the maintainer decided:

- Every milestone in `docs/plans/2026-12-27-development-plan.md` (M1-M6) goes into 8.0.0. Milestones can go out as `8.0.0-dev.N`; stable is cut last.
- 7.x gets no fixes after 8.0.0.
- Match what other toolkits have and do each part better, with no needless dependencies.

**Why:** the maintainer wants one complete major release instead of features spread over minors.

**How to apply:** do not propose cutting stable 8.0.0 before M6 or a 7.x backport. The plan's checkboxes show what is done. M1-M6 are merged since 2026-12-30, and the stable cut is prepared on `chore/8.0.0-stable`. Publishing to pub.dev needs the maintainer's explicit request.
