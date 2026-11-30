---
name: Root README mirrors ispect README
description: Root README.md (for GitHub) intentionally mirrors packages/ispect/README.md (for pub.dev). Keep their sources in sync by default.
type: project
originSessionId: 897f17a7-3328-4ca3-a674-d04c789805d1
---
Root `README.md` (rendered from `docs/readme/root.md`) and `packages/ispect/README.md` (rendered from `docs/readme/ispect.md`) are intentionally kept (almost) identical. The root README exists mainly so GitHub has something to show at repo root — the user treats it as a mirror of the `ispect` package README.

**Why:** user explicitly said: «чаще всего рутовый README.md и ispect/README.md будет одинаковым. Я рутовый держу лишь для гитхаба же». So divergence between the two sources should be the exception, not the default.

**How to apply:**
- When editing `docs/readme/ispect.md`, mirror the same change in `docs/readme/root.md` (and vice versa) unless there's a clear reason to diverge (e.g., pub-only badges, GitHub-only monorepo sections).
- Don't invent GitHub-vs-pub.dev layout differences on your own. If you think a divergence is justified, flag it and ask first.
- Always regenerate via `./bash/build_readme.sh` after editing any source in `docs/readme/`.
