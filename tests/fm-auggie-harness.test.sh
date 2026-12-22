#!/usr/bin/env bash
# tests/fm-auggie-harness.test.sh - portable regression for the auggie
# (Auggie CLI) crewmate/scout adapter: structural process identity, detection
# precedence over PI_CODING_AGENT, control tables, composer & busy-footer
# classification, spawn launch line & secondmate refusal, and the generated
# per-task extension driven over a Node mock API.
set -u

# shellcheck source=tests/fixtures.sh
. "$(dirname "${BASH_SOURCE[0]}")/fixtures.sh"

# shellcheck source=bin/fm-auggie-process-lib.sh
. "$ROOT/bin/fm-auggie-process-lib.sh"
# shellcheck source=bin/fm-agent-process-lib.sh
. "$ROOT/bin/fm-agent-process-lib.sh"
# shellcheck source=bin/fm-busy-lib.sh
. "$ROOT/bin/fm-busy-lib.sh"
# shellcheck source=bin/fm-composer-lib.sh
. "$ROOT/bin/fm-composer-lib.sh"
# shellcheck source=bin/fm-control-lib.sh
. "$ROOT/bin/fm-control-lib.sh"

HARNESS="$ROOT/bin/fm-harness.sh"
TMP_ROOT=$(fm_test_tmproot fm-auggie-harness)
fm_git_identity fmtest fmtest@example.invalid
export NODE_NO_WARNINGS=1

test_process_identity() {
  fm_auggie_args_are_auggie "node /opt/homebrew/bin/auggie --model claude-haiku-5-5" \
    || fail "node + /opt/homebrew/bin/auggie must match"
  fm_auggie_args_are_auggie "MainThread /usr/local/lib/node_modules/@augmentcode/auggie/auggie-v2.mjs" \
    || fail "MainThread + @augmentcode/auggie/auggie-v2.mjs must match"
  ! fm_auggie_args_are_auggie "node /tmp/other.js --note auggie" \
    || fail "unrelated node script mentioning auggie in a flag must not match"
  ! fm_auggie_args_are_auggie "auggie-helper --serve" \
    || fail "auggie-helper must not match"
  [ "$(fm_agent_process_classify "node" "node" "node /opt/homebrew/bin/auggie")" = agent ] \
    || fail "fm_agent_process_classify must classify auggie as agent"
  [ "$(fm_agent_process_classify "node" "node" "node /tmp/other.js")" = other ] \
    || fail "fm_agent_process_classify must classify unrelated node as other"
}

test_detection_precedence() {
  local out node_bin
  node_bin=$(command -v node) || fail "node is required for auggie harness test"
  mkdir -p "$TMP_ROOT/bin"
  cat >"$TMP_ROOT/bin/auggie" <<'EOF'
#!/usr/bin/env node
import { execFileSync } from "node:child_process";
console.log(execFileSync(process.argv[2], { encoding: "utf8" }).trim());
EOF
  chmod +x "$TMP_ROOT/bin/auggie"
  out=$(env -u CLAUDECODE -u FM_PI_HARNESS -u FM_OMP_HARNESS -u CURSOR_AGENT -u CURSOR_INVOKED_AS \
    PI_CODING_AGENT=true FM_AUGGIE_HARNESS=auggie \
    "$node_bin" "$TMP_ROOT/bin/auggie" "$HARNESS")
  [ "$out" = auggie ] || fail "auggie process with PI_CODING_AGENT=true must detect as auggie, got '$out'"

  ln -sf /bin/bash "$TMP_ROOT/bin/claude"
  # shellcheck disable=SC2016
  out=$(env -u PI_CODING_AGENT -u CURSOR_AGENT -u CURSOR_INVOKED_AS \
    CLAUDECODE=1 FM_AUGGIE_HARNESS=auggie \
    "$TMP_ROOT/bin/claude" -c '"$1"; :' _ "$HARNESS")
  [ "$out" = claude ] || fail "leaked FM_AUGGIE_HARNESS under claude must not override claude, got '$out'"
}

test_control_tables() {
  fm_control_harness_supported auggie || fail "auggie must be supported"
  [ "$(fm_control_harness_family auggie)" = auggie ] || fail "family must be auggie"
  fm_control_harness_supports_kind auggie ship || fail "auggie must support ship"
  fm_control_harness_supports_kind auggie scout || fail "auggie must support scout"
  ! fm_control_harness_supports_kind auggie secondmate || fail "auggie must refuse secondmate"
  [ "$(fm_control_interrupt_transport auggie)" = key ] || fail "interrupt transport must be key"
  [ "$(fm_control_interrupt_key auggie)" = Escape ] || fail "interrupt key must be Escape"
  [ "$(fm_control_interrupt_repeat auggie)" = 1 ] || fail "interrupt repeat must be 1"
  [ "$(fm_control_interrupt_press_gap auggie)" = 0.5 ] || fail "interrupt press_gap must be 0.5"
  case "$(fm_control_interrupt_hazard_signal auggie)" in
    *'Session Tree'*) ;;
    *) fail "interrupt hazard signal must include Session Tree" ;;
  esac
  [ "$(fm_control_exit_command auggie)" = /quit ] || fail "exit command must be /quit"
  [ "$(fm_control_harness_wiring_paths auggie /tmp/wt /tmp/st t1)" = "/tmp/st/t1.auggie-ext.ts" ] \
    || fail "wiring path must be /tmp/st/t1.auggie-ext.ts"
}

test_composer_and_busy_footer() {
  local rule screen_empty screen_pending
  rule='──────────────────────────────────────────────────'
  screen_empty=$(printf '%s\n› \n%s\n/tmp/repo (main)\nClaude Haiku 5.5 • low\n' "$rule" "$rule")
  screen_pending=$(printf '%s\n› hello world\n%s\n/tmp/repo (main)\nClaude Haiku 5.5 • low\n' "$rule" "$rule")
  [ "$(fm_composer_classify_screen $'styled=0\nidentity=1' "$screen_empty" "" $'auggie\tidle')" = empty ] \
    || fail "bare › in auggie separated composer must classify empty"
  [ "$(fm_composer_classify_screen $'styled=0\nidentity=1' "$screen_pending" "" $'auggie\tidle')" = pending ] \
    || fail "typed text after › in auggie separated composer must classify pending"
  printf ' ⠦ Working...\n' | fm_busy_lines_match auggie \
    || fail "auggie Working... spinner row must match fm_busy_lines_match"
  fm_busy_source_trusted auggie auggie-ext \
    || fail "auggie-ext must be a trusted busy source for auggie"
}

test_spawn_refuses_secondmate_and_drives_extension() {
  local home="$TMP_ROOT/home" proj="$TMP_ROOT/repo" wt="$TMP_ROOT/wt" fakebin
  mkdir -p "$home/config" "$home/data/t-auggie" "$home/state" "$proj"
  git -C "$proj" init -q -b main
  git -C "$proj" commit --allow-empty -m "init" -q
  git -C "$proj" worktree add -q -b fm/t-auggie "$wt" main
  fakebin=$(make_spawn_fakebin "$TMP_ROOT/fake" claude)
  cat >"$fakebin/auggie" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
  chmod +x "$fakebin/auggie"
  cat >"$home/data/t-auggie/brief.md" <<'EOF'
# Task

## Captain's intent

Test brief.

## Firstmate spec

Run test.
EOF

  local err
  err=$(PATH="$fakebin:$PATH" FM_BACKEND=tmux FM_HOME="$home" FM_STATE_OVERRIDE="$home/state" \
    FM_DATA_OVERRIDE="$home/data" FM_CONFIG_OVERRIDE="$home/config" \
    "$ROOT/bin/fm-spawn.sh" t-sm "$wt" auggie --secondmate 2>&1 || true)
  case "$err" in
    *'auggie is a verified crewmate/scout adapter only'*) ;;
    *) fail "expected secondmate refusal for auggie, got: $err" ;;
  esac

  : >"$TMP_ROOT/launch.log"
  local spawn_out
  spawn_out=$(FM_FAKE_LAUNCH_LOG="$TMP_ROOT/launch.log" FM_AUGGIE_READY_POLLS=1 FM_AUGGIE_POLL_INTERVAL=0.05 \
    fm_test_run_spawn "$home" "$wt" "$fakebin" t-auggie "$proj" \
    --scout --harness auggie --model claude-haiku-5-5 --effort high 2>&1 || true)

  local out
  out=$(cat "$TMP_ROOT/launch.log")
  case "$out" in
    *'FM_AUGGIE_HARNESS=auggie'*'--allow-indexing'*'--session '*'t-auggie.auggie-session.jsonl'*'-e '*'t-auggie.auggie-ext.ts'*'--model '*'claude-haiku-5-5'*'--thinking '*'high'*) ;;
    *) fail "launch command missing expected auggie flags: $out" ;;
  esac
  [ -f "$home/state/t-auggie.auggie-ext.ts" ] || fail "spawn must write t-auggie.auggie-ext.ts"

  # Re-arm the busy record retired by the simulated launch-gate timeout
  # and align the extension's --gen with the fresh armed generation.
  local armed_gen
  armed_gen=$("$ROOT/bin/fm-busy-event.sh" arm "$home/state" t-auggie --state busy --source fm-spawn --event launch)
  sed -i.bak "s/\"--gen\", \"[^\"]*\"/\"--gen\", \"$armed_gen\"/" "$home/state/t-auggie.auggie-ext.ts"

  # Drive the generated extension through Node and verify busy-state transitions
  # (agent_start -> busy, agent_end willRetry:true -> stays busy, agent_end -> idle).
  cat >"$TMP_ROOT/drive-ext.mjs" <<EOF
import ext from "$home/state/t-auggie.auggie-ext.ts";
const handlers = {};
const pi = { on: (name, fn) => { handlers[name] = fn; } };
ext(pi);
await handlers.agent_start({});
EOF
  node "$TMP_ROOT/drive-ext.mjs"
  local rec
  rec=$(fm_busy_record_read "$home/state" t-auggie)
  case "$rec" in
    "busy auggie-ext "*) ;;
    *) fail "expected busy auggie-ext after agent_start, got '$rec'" ;;
  esac

  cat >"$TMP_ROOT/drive-retry.mjs" <<EOF
import ext from "$home/state/t-auggie.auggie-ext.ts";
const handlers = {};
const pi = { on: (name, fn) => { handlers[name] = fn; } };
ext(pi);
await handlers.agent_end({ willRetry: true });
EOF
  node "$TMP_ROOT/drive-retry.mjs"
  rec=$(fm_busy_record_read "$home/state" t-auggie)
  case "$rec" in
    "busy auggie-ext "*) ;;
    *) fail "agent_end with willRetry:true must stay busy, got '$rec'" ;;
  esac

  cat >"$TMP_ROOT/drive-end.mjs" <<EOF
import ext from "$home/state/t-auggie.auggie-ext.ts";
const handlers = {};
const pi = { on: (name, fn) => { handlers[name] = fn; } };
ext(pi);
await handlers.agent_end({ willRetry: false });
await handlers.turn_end({});
EOF
  node "$TMP_ROOT/drive-end.mjs"
  rec=$(fm_busy_record_read "$home/state" t-auggie)
  case "$rec" in
    "idle auggie-ext "*) ;;
    *) fail "expected idle auggie-ext after agent_end, got '$rec'" ;;
  esac
}

test_process_identity
test_detection_precedence
test_control_tables
test_composer_and_busy_footer
test_spawn_refuses_secondmate_and_drives_extension
printf 'PASS: fm-auggie-harness\n'
