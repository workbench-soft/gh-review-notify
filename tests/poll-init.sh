#!/bin/bash
# A poll must not reach GitHub before all local files are ready.
set -euo pipefail
# shellcheck source=src/10-main.sh
source "$(dirname "$0")/../src/10-main.sh"
# shellcheck source=src/30-lifecycle.sh
source "$(dirname "$0")/../src/30-lifecycle.sh"
root=$(command mktemp -d)
trap 'rm -rf "$root"' EXIT
log_file="$root/log"
lookback_days=3
show_bots=0

fail() {
  echo "$1" >&2
  exit 1
}

gh() {
  : > "$root/api-called"
  case "$scenario" in empty-login*) return 0 ;; esac
  if [ "$scenario" = window ] &&
    [ "${since_date:-}" = 2026-12-12 ] &&
    [ "${since_time:-}" = 2026-12-12T23:59:59Z ]; then
    : > "$root/window-verified"
  fi
  return 1
}

date() {
  [ "$scenario" != clock ] || return 1
  # A second, date-only clock read would cross into the next day.
  case "$*" in
    *+%Y-%m-%dT%H:%M:%SZ) printf '%s\n' 2026-12-12T23:59:59Z ;;
    *+%Y-%m-%d) printf '%s\n' 2026-12-13 ;;
    *) command date "$@" ;;
  esac
}

mktemp() {
  printf '%s\n' "$root/work"
}

check_failure() {
  local scenario=$1 expected=$2
  cache_dir="$root/$scenario"
  lock_dir="$cache_dir/lock"
  seen_file="$cache_dir/seen.txt"
  updated_cache="$cache_dir/pr-updated.tsv"
  requests_cache="$cache_dir/review-requests.tsv"
  pending_file="$cache_dir/pending.tsv"
  mkdir -p "$cache_dir" "$root/work" || return 1
  rm -f "$root/api-called"
  case "$scenario" in
    seen) seen_file="$cache_dir/missing/seen.txt" ;;
    events) mkdir "$root/work/events.tsv" ;;
    pending) pending_file="$cache_dir/missing/pending.tsv" ;;
    empty-login-existing) printf "%s\n" acknowledged > "$seen_file" ;;
    existing)
      printf '%s\n' acknowledged > "$seen_file"
      pending_file="$cache_dir/missing/pending.tsv"
      ;;
  esac
  if (
    set --
    main "$@"
  ) > "$root/error" 2>&1; then
    echo "Unexpected success: $scenario" >&2
    return 1
  fi
  if [ "$scenario" = window ]; then
    test -e "$root/window-verified" || return 1
  elif [[ "$scenario" = empty-login* ]]; then
    test -e "$root/api-called" || return 1
  elif [ -e "$root/api-called" ]; then
    echo "GitHub called after local failure: $scenario" >&2
    return 1
  fi
  grep -q "$expected" "$root/error" || return 1
  test ! -e "$lock_dir" || return 1
  test ! -e "$root/work" || return 1
  if [ "$scenario" = existing ] || [ "$scenario" = empty-login-existing ]; then
    test "$(cat "$seen_file")" = acknowledged || return 1
  else
    test ! -e "$seen_file" || return 1
  fi
}

check_failure seen 'Could not initialize notification history' || exit 1
check_failure events 'Could not initialize the poll event file' || exit 1
check_failure pending 'Could not initialize the poll cache files' || exit 1
check_failure existing 'Could not initialize the poll cache files' || exit 1
check_failure clock 'Could not calculate the start of the lookback window' || exit 1
check_failure window 'Could not read your GitHub login' || exit 1
check_failure empty-login 'Could not read your GitHub login' || exit 1
check_failure empty-login-existing 'Could not read your GitHub login' || exit 1
echo 'Pass: poll initialization, account lookup and lookback cutoff are consistent'
