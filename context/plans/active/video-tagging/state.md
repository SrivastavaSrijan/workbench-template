# Plan State: video-tagging

## Current
- Phase: ready
- Iteration: 1
- Plan version: 1
- Depth: quick (compressed — live build window, hard stop 14:00)
- Last updated: 2026-09-21

## User Context (from INTAKE)
- Tech familiarity: React/TypeScript 5, system design 5, Django/DRF 2, Celery/Redis 2, CLIP 4
- Constraints: hard stop 14:00 build; presentation 14:30; solo; prototype quality with
  production-grade reasoning; every change must be explainable by the user
- Success criteria: all three requirements demonstrably work — upload, tag, multi-tag AND
  search — live and visibly asynchronous
- Working style: atomic commits per work package; explain every non-obvious change
- Target repo: /Users/srijansrivastava/Documents/Work/instawork-video-tagging

## Brainstorm (if ran)
- Not run — approach was already decided before the pipeline started

## Artifacts
| Artifact | Exists | Last Modified | Iteration |
|---|---|---|---|
| state.md | yes | 2026-09-21 | 1 |
| plan.md | yes | 2026-09-21 | 1 |
| handoff.md | yes | 2026-09-21 | 1 |
| progress.md | yes | 2026-09-21 | 1 |
| research (external) | docs/04-SCALE-DEEP.md, docs/05-TAGGING-DEEP.md in target repo | 2026-09-21 | — |
| analysis (challenge) | docs/planning/forge-challenge.md in target repo | 2026-09-21 | 1 |

## Decisions
| # | Topic | Decision | Rationale | Phase |
|---|---|---|---|---|
| 1 | Pipeline shape | Skip brainstorm and research; run challenge, intake, create, handoff | Research pre-existed and was verified; build window under 75 min | forge |
| 2 | Frontend | Keep React | User is strong in React and weak in Django/Celery; the code he can explain fluently is worth more than the theoretically higher-signal code | intake |
| 3 | Database | Postgres in Docker on 5433, SQLite behind USE_SQLITE=1 | 5432 was already taken; the ArrayField + GIN index is the schema story and SQLite cannot tell it | challenge |
| 4 | Tag schema | Normalized VideoTag as source of truth plus denormalized videos.tag_names text[] with GIN, written in one transaction | Only the normalized table holds confidence, time offsets and model_version; only the GIN array answers multi-tag AND in one index probe | challenge |
| 5 | Schema conflict | Drop the jsonb variant suggested in the tagging research; use the normalized table | jsonb reads as avoiding the modelling question to this audience | challenge |
| 6 | Celery insurance | CELERY_TASK_ALWAYS_EAGER behind an env var | Identical code path, demo survives a broken worker, honest to state aloud | challenge |
| 7 | Failure modes to build | Content-hash idempotency, failed status with error, tagged-with-empty-tags as success | ~25 lines total; their absence reads as negligence rather than as scope | challenge |
| 8 | Demo assets | Tag all 10 supplied clips before writing app code | Discovering a badly-tagging clip during the demo is the realistic failure | challenge |
| 9 | Demo shape | Seed 8 clips, upload 1 live, finish on colorbars returning [] | Seeded corpus makes search real; live upload proves the pipeline is genuinely async | intake |
| 10 | Backend framing | Architecture-level honesty about Django/Celery depth | More credible than a bluff, and keeps the backend surface small and explainable | intake |
| 11 | Repo hygiene | CLAUDE.md and README carry no interview-specific content; planning trail gitignored | The repository is shared with reviewers | create |

## Iteration Log
| # | From | To | Trigger | Notes |
|---|---|---|---|---|
| 1 | intake | challenge | Compressed pipeline under time pressure | Intake initially skipped — a mistake, caught by the user |
| 2 | challenge | intake | User corrected the React decision and supplied familiarity data | Re-ran intake properly; reversed the decision to cut React |
| 3 | intake | create | Intake answers locked win condition, framing and demo shape | Scaffolding completed, docs arranged, repo cleaned |
| 4 | create | ready | Plan, handoff and progress artifacts generated | Ready for /implement |
