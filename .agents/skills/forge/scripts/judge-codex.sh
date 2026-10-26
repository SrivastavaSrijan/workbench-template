#!/usr/bin/env bash
# Judge wrapper for Codex CLI. Pipes plan artifacts to codex exec with retry logic.
# Usage: ./judge-codex.sh <plan-dir> <prompt-file>
# Returns: JSON output from codex, or exit code 1 on failure.

set -euo pipefail

PLAN_DIR="${1:?Usage: judge-codex.sh <plan-dir> <prompt-file>}"
PROMPT_FILE="${2:?Usage: judge-codex.sh <plan-dir> <prompt-file>}"
TIMEOUT="${FORGE_JUDGE_TIMEOUT:-60}"
MAX_RETRIES="${FORGE_JUDGE_RETRIES:-2}"

# Portable timeout: GNU coreutils `timeout` is not present on stock macOS.
# Prefer `timeout`, then Homebrew's `gtimeout`, else run with no time limit
# (better than failing the judge outright just because coreutils is absent).
if command -v timeout &>/dev/null; then
    run_with_timeout() { timeout "$@"; }
elif command -v gtimeout &>/dev/null; then
    run_with_timeout() { gtimeout "$@"; }
else
    run_with_timeout() { shift; "$@"; }
fi

# Check codex is installed
if ! command -v codex &>/dev/null; then
    echo '{"error": "codex CLI not found", "fallback": true}' >&2
    exit 1
fi

# Assemble context
CONTEXT_FILE=$(mktemp)
trap 'rm -f "$CONTEXT_FILE"' EXIT

for artifact in research.md analysis.md plan.md; do
    artifact_path="$PLAN_DIR/$artifact"
    if [ -f "$artifact_path" ]; then
        echo "--- $artifact ---" >> "$CONTEXT_FILE"
        cat "$artifact_path" >> "$CONTEXT_FILE"
        echo "" >> "$CONTEXT_FILE"
    fi
done

PROMPT=$(cat "$PROMPT_FILE")

# Retry loop
for attempt in $(seq 1 $MAX_RETRIES); do
    if output=$(run_with_timeout "$TIMEOUT" codex exec --json "$PROMPT" < "$CONTEXT_FILE" 2>/dev/null); then
        # Extract the agent's review text from the JSONL event stream.
        # Current Codex CLI emits: {"type":"item.completed","item":{"type":"agent_message","text":...}}
        # and a final {"type":"turn.completed","usage":{...}} that carries NO text.
        # Older builds nested items under turn.completed — both shapes handled below.
        result=$(printf '%s' "$output" | python3 -c "
import sys, json
lines = sys.stdin.read().strip().split('\n')
for line in reversed(lines):
    line = line.strip()
    if not line:
        continue
    try:
        obj = json.loads(line)
    except json.JSONDecodeError:
        continue
    # Current shape: last agent_message item wins
    if obj.get('type') == 'item.completed':
        item = obj.get('item', {})
        if item.get('type') in ('agent_message', 'text') and item.get('text'):
            print(item['text'])
            sys.exit(0)
    # Legacy shape
    if obj.get('type') == 'turn.completed':
        for item in obj.get('turn', {}).get('items', []):
            if item.get('type') in ('agent_message', 'text') and item.get('text'):
                print(item['text'])
                sys.exit(0)
sys.exit(1)
" 2>/dev/null)

        if [ -n "$result" ]; then
            echo "$result"
            exit 0
        fi
    fi

    if [ "$attempt" -lt "$MAX_RETRIES" ]; then
        sleep $((attempt * 2))
    fi
done

echo '{"error": "codex failed after retries", "fallback": true}' >&2
exit 1
