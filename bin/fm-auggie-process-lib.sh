#!/usr/bin/env bash
# Auggie process identity.
# Sourced by bin/fm-agent-process-lib.sh, bin/fm-harness.sh, and
# bin/fm-tmux-lib.sh. This file is sourced by scripts and has no side effects
# on source.
#
# Why one owner: the Auggie CLI ships as a node bundle (@augmentcode/auggie,
# entry auggie -> auggie-v2.mjs), so a live auggie pane presents as `node`
# (macOS) or `MainThread` (Linux Node 24) rather than `auggie`. Only argv[1]
# - the script path - carries the identity, so liveness and own-harness
# classifiers must read the arguments rather than the bare interpreter name.
# Structural only, no subprocess.

# True when path $1 carries Auggie's own structural evidence: the basename is
# auggie or auggie-v2.mjs, or it sits inside the @augmentcode/auggie package
# tree. A bare interpreter is always rejected.
fm_auggie_path_is_auggie() {  # <path>
  local path=$1
  [ -n "$path" ] || return 1
  case "$path" in
    -*) return 1 ;;
  esac
  case "${path##*/}" in
    auggie|auggie-v2.mjs) return 0 ;;
  esac
  case "$path" in
    */@augmentcode/auggie/*) return 0 ;;
  esac
  return 1
}

# True when process $1 has Auggie's structural argv evidence on Linux
# (/proc/<pid>/cmdline preserves NUL-delimited argv boundaries).
fm_auggie_pid_is_auggie() {  # <pid>
  local pid=$1 token argv0='' index=0
  [ -r "/proc/$pid/cmdline" ] || return 1
  while IFS= read -r -d '' token; do
    if [ "$index" -eq 0 ]; then
      argv0=$token
      fm_auggie_path_is_auggie "$argv0" && return 0
      case "${argv0##*/}" in
        node|node-*|node[0-9]*|MainThread) ;;
        *) return 1 ;;
      esac
    else
      case "$token" in
        -*) ;;
        *) fm_auggie_path_is_auggie "$token" && return 0; return 1 ;;
      esac
    fi
    index=$((index + 1))
  done < "/proc/$pid/cmdline"
  return 1
}

# True when the whitespace-separated command line $1 is an Auggie process.
fm_auggie_args_are_auggie() {  # <args>
  local args=$1 argv0 rest token
  [ -n "$args" ] || return 1
  args=${args#"${args%%[![:space:]]*}"}
  argv0=${args%%[[:space:]]*}
  fm_auggie_path_is_auggie "$argv0" && return 0
  case "${argv0##*/}" in
    node|node-*|node[0-9]*|MainThread) ;;
    *) return 1 ;;
  esac
  rest=${args#"$argv0"}
  while [ -n "$rest" ]; do
    rest=${rest#"${rest%%[![:space:]]*}"}
    [ -n "$rest" ] || break
    token=${rest%%[[:space:]]*}
    rest=${rest#"$token"}
    case "$token" in
      -*) ;;
      *) fm_auggie_path_is_auggie "$token" && return 0; return 1 ;;
    esac
  done
  return 1
}

# True when either the live pid (if readable) or flattened args identify auggie.
fm_auggie_process_matches() {  # <args> [pid]
  local args=${1:-} pid=${2:-}
  [ -z "$pid" ] || ! fm_auggie_pid_is_auggie "$pid" || return 0
  [ -n "$args" ] && fm_auggie_args_are_auggie "$args"
}
