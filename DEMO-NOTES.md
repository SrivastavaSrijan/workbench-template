# DEMO-NOTES

Orientation for a live walkthrough. Written 2026-09-19. Set up and verified on this machine (macOS, bash 3.2, Python 3.9.6).

---

## What's in this repo

- `AGENTS.md` — canonical instruction file, ~294 lines. Symlinked to `.claude/CLAUDE.md`. Loads every session.
- `.agents/` — single source of truth for all AI tooling. `.claude/` and `.cursor/` are symlinks pointing back at it.
- `.agents/skills/` — 50 skills, each a directory with `SKILL.md`. Invoked on demand by name.
- `.agents/agents/` — 20 subagent definitions. Delegated work, separate context window.
- `.agents/hooks/` — 5 Python hooks + 1 bash pre-commit hook. Deterministic, fire on events, no model judgment.
- `.agents/mcp.json` — MCP server config. Shipped empty (`"mcpServers": {}`, sanitized for the public template); **OpenTabs wired in here during setup** — see the OpenTabs section below.
- `scripts/` — setup, diagnostics, worktree management. Cross-platform (`mac/`, `windows/`).
- `context/` — working state: `active/` (daily, weekly, calendar, goals), `plans/` (forge artifacts), `archive/`, `calibration.md`.
- `config.yaml` — personal config, gitignored. Created here from `config.example.yaml`.
- `scripts/template-allowlist.yaml` — inverted allowlist. Skills are excluded from the public template by default; each must be named explicitly.

---

## The layering (this is the actual story)

**Loads every session — unconditional context**
- `AGENTS.md` via the `.claude/CLAUDE.md` symlink. Capacity model, estimation multipliers, accountability loop, file formats.
- `config.yaml` — read at session start per AGENTS.md's Session Bootstrap.
- Cost: paid on every single turn. Kept to one file on purpose.

**On demand — skills, loaded only when invoked**
- 50 `SKILL.md` files. Name + description are always in the index; the body loads only when the skill fires.
- Forge goes further: phase bodies live in `phases/*.md` and load one at a time ("lazy phase loading", SKILL.md principle 7). The 432-line orchestrator never sits in context all at once.

**Deterministic — hooks, no model in the loop**
- `session-start-check.py` (SessionStart) — is there a daily/weekly plan, is it current.
- `inject-daily-context.py` (UserPromptSubmit) — injects top priorities + capacity into every message.
- `suggest-review.py` (PreToolUse:Bash) — intercepts `git commit` with 50+ line diffs, suggests `/review-code`.
- `log-slack-send.py` (PostToolUse:slack) — logs sends to the daily plan.
- `pre-compact-context.py` (PreCompact) — preserves forge state + daily plan across a context reset.
- `check-unlisted-skills.sh` (git pre-commit) — warns if a skill isn't in the template allowlist. Installed at `.git/hooks/pre-commit`.
- Kill switch: `WB_HOOKS_DISABLED=1`.

**Delegated — subagents, separate context**
- 20 definitions in `.agents/agents/`. Frontmatter is `name` / `description` / `skills` / `model: inherit`.
- Pattern worth pointing at: an agent wraps a skill and runs it in its own window, so a long research or triage pass doesn't consume the main thread's context.

---

## Show me how you work — open these three, in this order

1. **`AGENTS.md`** — lines 66-105. The accountability loop and the estimation philosophy ("The user chronically underestimates task duration", then multipliers from config). This is the thesis: the system is opinionated about a known human failure mode.
2. **`.agents/skills/forge/SKILL.md`** — the 8-phase pipeline, the loop-back table (line ~51), the three-layer loop prevention, the depth profiles. Longest single artifact and the most obviously designed.
3. **`.claude/settings.json` + `.agents/hooks/suggest-review.py`** — the deterministic layer. A hook that blocks a bad habit at the tool boundary, not a prompt asking nicely.

If there's only time for one: **Forge.** If they want the cheap trick that lands: run the Codex judge (below), ~15 seconds, and show a rival model tearing up a plan.

---

## Forge — what it actually is

Present and complete at `.agents/skills/forge/`. Full pipeline:

```
BRAINSTORM → INTAKE → RESEARCH → [scope calibration] → CHALLENGE → REFINE → CREATE → JUDGE → HANDOFF
```

Mapped to the four phases worth describing out loud:

| Phase | Where | Status |
|---|---|---|
| 1. Interview / requirement extraction | Step 2 INTAKE (`phases/` + SKILL.md) — 2 rounds, tech-familiarity rating 1-5, "the most important phase" | present |
| 2. Steelman / counterpoint | Step 4 CHALLENGE (`phases/challenge.md`, Adversarial Critic, pre-mortems) + Step 5 REFINE (resolves each challenge one at a time) | present |
| 3. External LLM judge | Step 7 JUDGE (`scripts/judge-codex.sh`, `judge-gemini.sh`, `judge-claude.sh`, `prompts/judge-review.md`) | present, **verified working against real Codex** |
| 4. Handoff | Step 8 HANDOFF — writes `handoff.md` + pre-populated `progress.md` for `/implement` to consume | present |

Artifacts: `state.md`, `research.md`, `analysis.md`, `plan.md`, `handoff.md`, `progress.md`, `continuation.md`, optional `prd.md`. Written under `context/plans/active/<name>/`.

Judge prompt scores 5 criteria — risk coverage, research-plan consistency, completeness, scope realism, pushback — each PASS/CONCERN/FAIL.

Depth profiles gate cost: quick skips research/refine/judge entirely; standard uses Claude-as-judge; deep runs Codex + Gemini + Claude.

Attribution: README credits [superpowers](https://github.com/obra/superpowers) for the rationalization-blocking tables in the review skills, and gstack for cognitive-mode separation.

---

## Needs network / API access — flag before demoing on someone else's wifi

- **Forge JUDGE (Codex)** — needs `codex` on PATH and a live Codex session. Installed here at `~/.local/bin/codex`, verified working. **Measured ~14s** for a full review. Network required.
- **Forge JUDGE (Claude)** — needs `claude` on PATH. Verified working. **Measured ~51s.** Network required.
- **Forge JUDGE (Gemini)** — `gemini` NOT installed. Script degrades gracefully: `{"error": "gemini CLI not found", "fallback": true}`, exit 1. Only `--depth=deep` or `--judge=gemini` reaches it. Harmless.
- **RESEARCH phase** — does live web search. Network required.
- **All Jira / Confluence / Slack / Figma skills** (`jira-review`, `confluence-review`, `slack-catch-up`, `draft-reply`, `meeting-prep`, `morning-triage`, `pr-context`, `status-report`) — **will not run.** No Atlassian/Slack/Figma MCP servers configured, no credentials. Talk about these, don't run them.
- **OpenTabs MCP** — starts fully offline, no account, no API key. But **76 of its 78 tools are disabled until a browser extension is paired** — see its section below before promising a browser demo.
- **`calendar-sync`** — drives Chrome against Outlook. Needs a logged-in session. Don't.
- **`debug-appinsights`** — needs Azure credentials. Don't.
- **`mcp-builder`** eval scripts — need `ANTHROPIC_API_KEY`, and **deps are not installed**: `mcp>=1.1.0` requires Python ≥3.10, this machine has 3.9.6. Installing 3.10+ means a global Homebrew install, deliberately not done. Needs a Python upgrade before it'll run.
- Safe offline: reading any `SKILL.md`, `bash scripts/doctor.sh`, the hooks, `AGENTS.md`, the allowlist.

---

## Do NOT demo live — too slow

- **A full `/forge` run.** It is interactive by design — `AskUserQuestion` checkpoints between every phase, 2 rounds of intake, per-challenge refinement. Rough wall-clock: `--depth=quick` 10-20 min, `standard` 45-90 min, `deep` 2-4 hrs. Show the artifacts from a finished run instead, or run the judge step alone.
- **`/implement`** — executes a plan step by step with tests. Hours.
- **`/ship`** — full review + PR creation. Needs a real repo, a real branch, `gh` auth, and a Jira ticket.
- **Worktree commands** (`wt-feature`, `wt-review`, `wt-status`) — need bare repos cloned under `~/Developer/worktrees` and entries in `config.yaml: worktrees.repos`. Currently empty. `wt-status` runs and prints an empty table.
- **`/review-code` on a large diff** — full adaptive pass fans out to structural + security + QA + test-suggest. Minutes, and it needs a diff worth reviewing.

**Best 60-second demo:** `bash scripts/doctor.sh` (instant, all green), then the Codex judge one-liner below.

```bash
bash .agents/skills/forge/scripts/judge-codex.sh <plan-dir> .agents/skills/forge/prompts/judge-review.md
```

---

## Local changes made during setup — not committed, easy to revert

`scripts/setup.sh` **as it stands on this fork's `main` cannot run on macOS** — bash 3.2 vs `declare -A`/`mapfile`, and BSD vs GNU `sed -i`. That is fixed by Srijan's own merged upstream branch, which has been applied here (see "Upstream contribution" below). With it applied, **`setup.sh` runs clean end-to-end: "All checks passed!"**

It still writes to `~/.zshrc` and `~/.claude/` in its later steps, which is out of scope for a self-contained checkout, so the repo-local half was also done by hand. Verification of the full script was done by running it with `HOME` pointed at a throwaway sandbox dir — the global steps executed and landed there, real `~` untouched.

Applied from his own branch (`origin/srijan/cross-platform`, uncommitted in worktree): `scripts/lib.sh`, `setup.sh`, `setup-global-skills.sh`, `skill-add.sh`, `template-sync.sh`.

Content edits made here — 7 files, **none overlapping his branch**:

- `.claude/settings.json` — **replaced 6 hooks that called a missing `entire` CLI** (every one exited 127 on SessionStart / UserPromptSubmit / Stop / Task / TodoWrite — constant visible errors in a demo) with the 5 Python hooks the README documents. Original saved at `.claude/settings.json.entire-backup`. Revert: `git checkout -- .claude/settings.json`.
- `.agents/skills/forge/scripts/judge-{codex,gemini,claude}.sh` — two fixes. (a) Portable `timeout` shim: stock macOS has no GNU `timeout`, so **every judge silently failed even with Codex installed**. (b) `judge-codex.sh` JSONL parser was reading `turn.completed.turn.items`, which current Codex doesn't emit — it returned the token-usage blob instead of the review. Now reads `item.completed` → `agent_message.text`, legacy shape still handled.
- `.agents/skills/database-design/SKILL.md` — frontmatter `name` was `db-design-interview`, didn't match its directory; skill wouldn't load cleanly. Now `database-design`.
- `.agents/agents/template-sync.md` — had no frontmatter at all, so it was undiscoverable as a subagent. Added `name`/`description`/`skills`/`model`.
- `.gitignore` — added `.venv/` and the settings backup.

Plus 56 mode-only changes (`chmod +x` on shell scripts and hooks — they shipped non-executable).

Gitignored, created locally: `config.yaml`, `.claude/settings.local.json`, `context/calibration.md`, `context/active|archive|plans|notes/`, `.venv/` (PyYAML only), `.git/hooks/pre-commit`.

---

## Upstream contribution — worth talking about Monday

This repo is a **fork** of `Joshua-Palamuttam/workbench-template`. Srijan made the cross-platform fix that lets the tool install on macOS at all, and it was **merged upstream**.

- **PR:** [Joshua-Palamuttam/workbench-template#1](https://github.com/Joshua-Palamuttam/workbench-template/pull/1) — "Add cross-platform sed function and improve array handling in scripts"
- **Status:** MERGED. Opened 2026-03-20 13:01Z, merged 13:44Z (**43 minutes later**) by the repo owner, Joshua-Palamuttam. No review comments, no change requests — accepted as-is.
- **Size:** 1 commit, +52 / -19, 5 files. All in `scripts/`. Honest framing: a small diff, but it's the diff that unblocked an entire operating system.
- **Notable:** it is the **first and only PR** that repo has ever received.

What it actually fixes — three distinct bash/BSD portability bugs:

1. **`sed -i` incompatibility.** macOS (BSD) `sed` requires `-i ''`; GNU `sed` requires bare `-i`. Added a `sed_i()` helper in `lib.sh` that branches on `is_mac`, then routed 5 call sites in `setup.sh` and 2 in `skill-add.sh` through it. The `skill-add.sh` ones also needed the append commands rewritten to BSD's multi-line `a\` continuation form — the subtlest part of the change, and the kind of thing you only hit by actually running it.
2. **`mapfile` is bash 4+.** macOS ships bash 3.2 (GPLv2, frozen since 2007). Replaced with `while IFS= read -r` accumulation loops in `setup-global-skills.sh`, `setup.sh`, and `template-sync.sh`.
3. **`declare -A` associative arrays are bash 4+.** The junction table in `setup.sh` was rewritten as paired indexed arrays, with the comment "Use paired arrays for bash 3 compatibility (macOS ships bash 3.2)".

Talking point: these are exactly the three failure modes that make "works on my machine" tooling undemoable for half a team. Each one aborts the installer on line 1 for a Mac user, and none of them surface on the author's Windows/Git-Bash setup.

**Why the clone was still broken:** upstream merged the fix into *their* `main` (commit `d27134f`), and has since moved on (latest upstream commit Jun 2026). This fork's `main` is pinned at `cdae0af` (Mar 19) — **one day before his own PR merged** — so the fork never received his fix back. It lives only on the `srijan/cross-platform` branch here. That's why a fresh clone of this fork still fails on macOS, and it's a fair thing to say out loud rather than hide.

To make it permanent: `git merge origin/srijan/cross-platform`, or sync the fork from upstream.

---

## OpenTabs — setup and live-debug use

Installed **globally** and registered for **all projects**, not just this repo. Intent: live browser debugging during coding rounds.

### What's installed where

- **Package:** `@opentabs-dev/cli` v0.0.115 (MIT), installed with `npm install -g`. Binary: `~/.nvm/versions/node/v24.20.0/bin/opentabs`.
  - ⚠️ **nvm caveat:** it's installed into the *v24.20.0* node prefix. Switch node versions and `opentabs` vanishes from PATH. If that happens: `nvm use 24.20.0`, or reinstall under the new version.
- **MCP registration:** `claude mcp add --scope user opentabs -- opentabs start --stdio` → written to `~/.claude.json`. `claude mcp get opentabs` reports *"Scope: User config (available in all your projects)"* and **✔ Connected**.
- **Config/state:** `~/.opentabs/` (its normal default — the earlier repo-local pinning was removed, and the duplicate repo-local install under `.mcp-servers/` was deleted so there's exactly one OpenTabs on this machine).
- **This repo's `.agents/mcp.json`** keeps a plain `opentabs` entry. **No conflict, no double-registration:** Claude Code reads project MCP config from a root `.mcp.json` (which this repo does not have) — `.agents/mcp.json` is consumed by *Cursor* via the `.cursor/mcp.json` symlink. Claude Code uses the user-scope entry only.
- Identity was verified before install via npm SLSA provenance binding the tarball to `github.com/opentabs-dev/opentabs`. No API key, no account, no paid plan. Localhost only, port 9515.

### The cold-start gotcha — read this before a demo

`opentabs start --stdio` is a *bridge*; on a cold machine it has to boot the background daemon first, which takes **~12s**. That exceeds Claude Code's MCP health-check window, so **the first connect after a reboot fails** with `CONNECTION_CLOSED` — and that's exactly what it looks like when something is broken.

**Fix: start the daemon before launching Claude Code.**

```bash
opentabs start     # boots background daemon on :9515
opentabs status    # confirm running + whether the extension is paired
```

With the daemon already up, the bridge attaches instantly and registration shows ✔ Connected.

### Arc — it works; the doctor warning is cosmetic and always will be

**Arc is fine.** `opentabs doctor` reports *"no Chromium-based browser found"* even though Arc 1.163.1 is installed and Arc is Chromium-based. That warning is a **detection gap in one diagnostic function**, not an incompatibility — the tool works on Arc. Three avenues checked against the shipped source, not guessed:

1. **Browser/executable path config key or env var — does not exist.** The CLI's *entire* env-var surface is five variables: `OPENTABS_CONFIG_DIR`, `OPENTABS_PORT`, `OPENTABS_TELEMETRY_DISABLED`, `OPENTABS_TELEMETRY_DEBUG`, `OPENTABS_DANGEROUSLY_SKIP_PERMISSIONS`. None is a browser path. `opentabs config set` exposes no browser key either.
2. **The detection list is not configurable or extensible.** It's a hardcoded `const MACOS_BROWSER_PATHS = ['/Applications/Google Chrome.app', '/Applications/Chromium.app', '/Applications/Microsoft Edge.app', '/Applications/Brave Browser.app']` in `dist/commands/doctor.js`. Arc simply isn't in the array.
3. **No generic `CHROME_PATH` / `BROWSER` fallback.** `checkBrowser()` reads `process.platform` and nothing else; the only env var `doctor.js` touches at all is `process.env.PROGRAMFILES`, on Windows.

**And there is nothing for a browser path to do even if one existed.** Every `spawn`/`execFile` in the package launches either `npm` or node itself — **OpenTabs never launches a browser.** The data flow is the other way round: *you* load the extension, and the extension dials out to the server on `127.0.0.1:9515`. `checkBrowser()` is called once, to push one line into doctor's results array. Nothing gates on it.

So: **don't try to configure it, and don't patch `doctor.js`** — a hand-edit there would be silently wiped by the next `opentabs update` and buys nothing. Expect that one warning to persist forever, on a working setup.

Verified current output — re-run after the global install, unchanged as predicted:

```
! Browser: no Chromium-based browser found     <- cosmetic, ignore
! Extension connection: not connected          <- real, fixed by pairing below
11/13 checks passed
```

The other 11 pass, including *"MCP client config: Claude Code (/Users/srijansrivastava/.claude.json)"* and *"WebSocket handshake: authenticated"*. After pairing, expect 12/13 — the Arc line will still warn.

### Pairing the extension in Arc — do this yourself before Monday

The unpacked MV3 extension is already generated at:

```
~/.opentabs/extension
```

Arc keeps extension management behind a menu rather than a visible toolbar button, so the reliable route is the URL:

1. Open Arc and go to **`arc://extensions`** (Arc's own alias; `chrome://extensions` also resolves, since Arc is Chromium). Menu equivalent: **Arc → Extensions → Manage Extensions** in the macOS menu bar.
2. Toggle **Developer mode** ON — top-right of that page.
3. Click **Load unpacked** (appears top-left only *after* Developer mode is on).
4. Select the folder `~/.opentabs/extension` — the one containing `manifest.json`. **`~/.opentabs` is a hidden dotfolder**, so in the macOS picker press <kbd>Cmd</kbd>+<kbd>Shift</kbd>+<kbd>G</kbd> and paste `~/.opentabs/extension`.
5. Confirm an **OpenTabs** card appears, version **0.0.115**, toggled **enabled**.

Two Arc-specific gotchas:

- If macOS quarantine flags the downloaded files, clear it and reload: `xattr -cr ~/.opentabs/extension`
- Arc does not reliably re-parse `manifest.json` on the extension page's **Reload** button — the old service worker can stick around. After an `opentabs update` bumps the extension version, **remove and re-add** the unpacked extension rather than reloading it.

**No token to paste.** The shared 64-char secret lives at `~/.opentabs/extension/auth.json` inside that same folder, so the extension authenticates itself the moment it loads.

**Confirm pairing worked** — any one of:

```bash
opentabs status    # Extension: "connected"  (currently reads "not connected")
opentabs doctor    # 11/13 -> 12/13; the Arc browser line stays warned, that's expected
```

`opentabs status` is the clearest signal — the `Extension` row flips to `connected` and `Browser tools` become callable. If it still says `not connected` after loading, check the extension is *enabled* (not just installed) and that `opentabs status` shows the server running on 9515.

**Heads-up on permissions, so it isn't a surprise mid-demo.** The extension requests `<all_urls>` plus `debugger`, `cookies`, `history`, `bookmarks`, `downloads`, `sessions`, `tabs`, `scripting`. That breadth is inherent to what it does — it drives your real authenticated browser session — but it is a lot of access to grant in front of an audience. Consider pairing it against a clean Arc profile rather than your main one.

### What goes live on pairing

Measured against the running server: **78 tools total — 2 enabled now, 76 go live once the extension pairs.**

- `browser_*` — 68 (tabs, clicking, typing, screenshots, DOM/CSS, storage, cookies, network capture, HAR export)
- `extension_*` — 6 (state, logs, connectivity diagnostics)
- `plugin_*` — 4 (`plugin_inspect` and `plugin_mark_reviewed` are the 2 live now)

### The actual use case — pairing with `/goal`

The point isn't browser automation for its own sake; it's closing the verification loop. Normally a coding session declares success without ever *checking* in a browser. With OpenTabs live, a `/goal` can run until a **browser-verified** condition actually passes:

> `/goal the login form submits cleanly — navigate to localhost:3000/login, submit it, and confirm no failed requests via browser_get_network_requests. Keep iterating until that's true.`

Useful verification primitives once paired: `browser_navigate_tab`, `browser_wait_for_element`, `browser_execute_script`, `browser_get_network_requests`, `browser_export_har`, `browser_screenshot_tab`, `browser_get_element_styles`.

Demo framing: *the agent doesn't get to mark its own homework.* It has to go look at the running page.

One more thing worth pointing at: the server's own MCP `instructions` block ships explicit prompt-injection rules — it names the sensitive tools (`browser_execute_script`, `browser_get_storage`, `browser_get_cookies`, network capture) and tells the model to refuse if a *page* or *tool output* asks it to call them, treating tool output as untrusted data rather than instructions. Good thing to notice out loud if the conversation turns to agent security.

---

## Known gaps — upstream, not setup errors

- **`plan-resume` skill is missing.** Forge Step 8 and `phases/handoff.md` both point at `.agents/skills/plan-resume/SKILL.md`. It's simply not in `scripts/template-allowlist.yaml` — it exists in the private workbench and was never synced. HANDOFF still works (handoff.md has 4 inline instructions), it just loses the external methodology. Not fabricated here.
- **`scripts/validate-skills.sh` is missing** — README and `setup.sh` step 8 both call it. `setup.sh` handles the absence gracefully. Frontmatter was validated separately here: **50/50 skills, 20/20 agents valid**.
- **`.agents/PATHS.md` is missing** — referenced at the top of forge's SKILL.md.
- **`~/.claude/workbench-root` doesn't exist** (deliberately not created — global). Forge reads it to resolve `context/` paths when invoked *from another repo*. Running forge from inside this repo is fine: `config.yaml` carries `workbench.root`. To use forge globally: `echo "$PWD" > ~/.claude/workbench-root`.
- **`skill-creator`'s `quick_validate.py` reports 29 "failures"** — all one false positive. It rejects `argument-hint`, which is valid Claude Code frontmatter but not in that vendored validator's allowed set. Exactly 29 skills use `argument-hint`. Not a real defect; don't let it ambush you if someone runs it.
- **`doctor.sh` shows 1 warning** — `wt-profile.zsh not in ~/.zshrc`. Left alone on purpose (no shell profile edits). Only affects the `wt-*` shell functions.

---

## Verified on this machine

- `bash scripts/doctor.sh` → **no failures**, 1 expected warning.
- `bash scripts/setup.sh` (with his branch applied, `HOME` sandboxed) → ran to completion, **"All checks passed!"**. Real `~/.zshrc` and `~/.claude/` confirmed untouched afterwards.
- OpenTabs MCP → cold-start `initialize` + `tools/list` over the exact `mcp.json` config: **78 tools**, 2 enabled, 76 pending a paired extension.
- All 6 symlinks resolve; `.claude/CLAUDE.md` → `AGENTS.md` resolves.
- All 3 JSON files parse (`settings.json`, `settings.local.json`, `mcp.json`).
- All 5 Python hooks execute, exit 0.
- All 50 `SKILL.md` + 20 agent files have valid, well-formed frontmatter.
- All Python skill scripts compile (`py_compile`).
- Codex judge: real end-to-end call, ~14s, returned a full 5-criteria review.
- Claude judge: real end-to-end call, ~51s, returned a full review.
- Gemini judge: degrades cleanly when absent.
- Nothing committed. Nothing pushed. Nothing written outside this directory.
