# Plan: video-tagging

## Problem

Register videos, tag their contents automatically with a lightweight vision model, and
search the corpus by any combination of those tags. Framed as a hackathon-style prototype
that must carry production-grade reasoning, against a stated workload of one million
hours of video per month.

## Approach

Django + DRF for the API, Celery on Redis for the processing pipeline, Postgres for
storage, React + Vite for the client. Tagging is CLIP ViT-B/32 zero-shot against a
curated prompt vocabulary — local, no API key, ~0.45s per video warm.

The design point: **one million hours a month is 1,389× realtime.** That makes the system
a bytes-and-GPU-seconds problem rather than a request problem, and it is why the bottleneck
ranking puts the upload path first and inference second.

## Scope

**In:** video registration with content-hash idempotency; asynchronous tagging with
observable status transitions; multi-tag AND/OR search backed by a GIN index; a React
client that makes the asynchrony visible.

**Out:** authentication, object storage, presigned uploads, GPU batching, vector search,
adaptive sampling, pagination UI, tests beyond a smoke check.

## Decisions locked in

| Topic | Decision |
|---|---|
| Tag schema | Normalized `VideoTag` as source of truth, plus denormalized `tag_names text[]` with a GIN index, written in one transaction |
| Multi-tag search | `@>` for AND, `&&` for OR — one index serves both |
| Retrofit-expensive columns | `model_version`, `start_ms`, `end_ms` added now, nullable and unused |
| Idempotency | sha256 content hash with a unique constraint; collision returns the existing record |
| Empty tags | `tagged` with `[]` is a success, not a failure |
| Model | CLIP ViT-B/32 zero-shot with a distractor vocabulary as a "none of the above" sink |
| Database | Postgres on 5433; SQLite behind an env flag as a last resort |
| Worker | Model preloaded at boot; `ALWAYS_EAGER` escape hatch |

## Risks

| Risk | Mitigation |
|---|---|
| Over-subscribed schedule — 5 steps, ~45 min | Cut list ordered in handoff.md; freeze at 13:50 |
| Celery worker misbehaves | `CELERY_TASK_ALWAYS_EAGER=1`, identical code path |
| Postgres unavailable | `USE_SQLITE=1`, loses the GIN story |
| A clip tags badly during the demo | All 10 clips pre-tagged; baseline recorded |
| Unexplainable backend code in review | Working agreement requires a why-comment per non-obvious line and a walkthrough entry per step |

## Work breakdown

See `handoff.md`. Five steps: data model, Celery task, API, React UI, seed and rehearse.

## References

- Scale analysis and cost model: `docs/04-SCALE-DEEP.md` in the target repo
- Model decision and benchmarks: `docs/05-TAGGING-DEEP.md`
- Prototype vs production gap: `docs/03-GAP.md`
