# Handoff: video-tagging

**Target repo:** `/Users/srijansrivastava/Documents/Work/instawork-video-tagging`
**Branch:** `main` — this is a short demo build; do not create a feature branch.
**Hard stop:** 14:00. Freeze at 13:50 and rehearse.

Read `CLAUDE.md` in the target repo first. It is the working agreement: atomic commit per
step, explain every non-obvious Django/Celery line, stop and report after each step.

## The ONE thing this plan must get right

All three requirements demonstrably working, live and visibly asynchronous: register a
video, tag it with a real model, and search by a combination of tags. Polish loses to
working. Extra features lose to rehearsal.

## Hard rules

- `api/tagger.py` is verified and benchmarked. **Do not refactor, reformat or retune it.**
- ffmpeg 9.0.1 removed `-vsync`. transformers 5.x returns `BaseModelOutputWithPooling`,
  not a Tensor. Both are already handled. Restoring either "fix" breaks the pipeline.
- Postgres is on **5433**. Redis on 6379. Both already running.
- Vite already proxies `/api` to Django. **Do not add CORS configuration.**
- `tagged` with an empty tag list is a **success**, never a failure.
- Update `docs/PROGRESS.md` and append to `docs/WALKTHROUGH.md` before finishing a step.

## Already done before implementation starts

- Repo scaffolded and cleaned: Django + DRF + Celery config, React 19 + Vite, typed API client.
- `config/settings.py` points at Postgres 5433, sets `MEDIA_ROOT`, configures Celery
  including a `CELERY_TASK_ALWAYS_EAGER` escape hatch.
- `manage.py check` passes; `migrate` has run.
- `.venv` has torch 2.14, transformers 5.17, celery 5.6.3, django 6.1.1. MPS available.
- All 10 supplied clips already tagged — baseline in `docs/07-tag-baseline.txt`.
- Docs arranged for presentation in `docs/`, indexed by `docs/README.md`.

## Known tag baseline — the demo depends on this

`hotel-housekeeping` + `folding-linens` (AND) matches clips 1, 8, 9. Adding
`folding-clothes` narrows to clip 9 alone. `colorbars.mp4` returns `[]`.

## Steps

### Step 1: Data model — Video and VideoTag with GIN index
`Video`: file, original_name, content_hash (unique), status, error, tag_names ArrayField,
created_at. `VideoTag`: video FK, tag, confidence, start_ms, end_ms, model_version, with a
unique constraint on (video, tag, model_version) and an index on (tag, -confidence).
Add the GIN index on `tag_names` via `RunSQL` in the migration.
`start_ms`/`end_ms`/`model_version` are nullable and unused today — they are nearly free
now and expensive to retrofit across billions of rows.
files: `api/models.py`, `api/admin.py`, `api/migrations/0001_initial.py` | est 8 min

### Step 2: Celery task with failure states
`api/tasks.py`. Preload the model in `worker_process_init` so no request pays the ~7s load.
Set `processing`, then tag, then write `VideoTag` rows and `tag_names` in one
`transaction.atomic()`, then set `tagged`. On exception set `failed` with the error text
and retry with backoff, bounded.
files: `api/tasks.py` | est 10 min

### Step 3: API endpoints
`POST /api/videos` (multipart; sha256 the bytes; hash collision returns 200 with the
existing record, not 409; enqueue and return immediately).
`GET /api/videos/{id}` (status, error, tags with confidences).
`GET /api/videos?tags=a,b&mode=all` — `mode` defaults to `all`; `tag_names__contains` is
`@>` for AND and `tag_names__overlap` is `&&` for OR, and one GIN index serves both.
`GET /api/tags` (distinct tags with counts).
files: `api/serializers.py`, `api/views.py`, `api/urls.py` | est 10 min

### Step 4: React UI
Upload form, a status chip that polls and visibly moves `pending → processing → tagged`,
tag chips with an AND/OR toggle, and a results list showing confidences. No component
library. This is the user's strong area — move fast and don't over-explain it.
files: `frontend/src/App.tsx`, `frontend/src/api.ts`, `frontend/src/types.ts` | est 15 min

### Step 5: Seed and rehearse, then stop building
Management command or script registering **8** clips from `demo/` (hold one back for the
live upload, plus colorbars). Then cold-restart Django, the worker and Vite, and run the
full demo once: search, live upload, colorbars returning `[]`.
files: `api/management/commands/seed_demo.py` | est 10 min

## If behind schedule, cut in this order
1. `GET /api/tags` and the chips → a plain comma-separated text input
2. Celery → `CELERY_TASK_ALWAYS_EAGER=1`, and say so aloud
3. Postgres → `USE_SQLITE=1` (loses the GIN story; last resort)

Record anything cut in `docs/PROGRESS.md` so it can be named deliberately.
