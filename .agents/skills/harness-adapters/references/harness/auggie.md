# Auggie CLI (`auggie`)

Verified with `@augmentcode/auggie` 1.2.3 (`auggie`, Node bundle `auggie-v2.mjs`) on macOS arm64, in a Herdr 0.9.5 lab session and through `bin/fm-spawn.sh`, `bin/fm-control.sh`, `bin/fm-send.sh`, and `bin/fm-teardown.sh`.

## Surface and scope

| Axis | Verified behavior |
| --- | --- |
| Scope | Crewmate and scout only; `--secondmate` is refused. |
| Launch | Positional brief (`$(fm-operational-input.sh encode launch-brief < brief)`) with `--allow-indexing`, `--session <state>/<id>.auggie-session.jsonl`, and `-e <state>/<id>.auggie-ext.ts`. |
| Model & effort | `--model <id>` (discovered via `auggie model list --json` or `auggie model list`); `--thinking low\|medium\|high\|xhigh\|max` (auggie warns and falls back to the model default if a specific model exposes a narrower set). |
| Busy state | `state/<id>.auggie-ext.ts` hooks `agent_start` -> `busy`, `agent_end` -> `idle` (skipped when `event.willRetry === true`), and `turn_end` -> watcher notification (`source: auggie-ext`). Auggie has no `agent_settled` event. |
| Herdr reporting | `auggie` is not in Herdr's native detection manifest, so the extension reports `working`/`idle` on `session_start`, `agent_start`, and `agent_end`, and `release-agent` on `session_shutdown`, as `--source firstmate:auggie --agent auggie`. |
| Identity | Runs as `node .../auggie ...` (or `MainThread` on Linux Node 24) and sets `PI_CODING_AGENT=true`. `bin/fm-auggie-process-lib.sh` matches `auggie`/`auggie-v2.mjs`/`@augmentcode/auggie` in argv, and `bin/fm-spawn.sh` sets `FM_AUGGIE_HARNESS=auggie` so `bin/fm-harness.sh` resolves `auggie` ahead of `PI_CODING_AGENT`. |
| Composer & steering | Uses the separated `───` composer shape with `› ` prompt prefix; `bin/fm-composer-lib.sh` treats bare `›` as empty, `› <text>` as pending, and `Working...` as the delivery-busy row. Typing and pressing Enter while busy steers immediately. |
| Interrupt & hazard | Single `Escape` (`press_gap=0.5`); `Escape Escape` on idle opens `Session Tree` (`Type to search:`), registered as the interrupt hazard signal. |
| Exit | `/quit`. |
| Trust & onboarding | `--allow-indexing` skips the per-worktree workspace-indexing prompt; `"Do you trust this folder?"` and `"Welcome to Auggie"` are never auto-accepted and fail the launch gate loudly. |

## Gaps

No primary Stop guard, watcher protocol, or secondmate supervision contract is verified for `auggie`.
