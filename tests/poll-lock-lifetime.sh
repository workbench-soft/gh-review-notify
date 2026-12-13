#!/bin/bash
# Exercise the real advisory lock across separate processes.
set -euo pipefail
lifecycle="$(dirname "$0")/../src/30-lifecycle.sh"
# shellcheck source=src/30-lifecycle.sh
source "$lifecycle"
root=$(mktemp -d)
trap 'exec 9>&-; rm -rf "$root"' EXIT
lock_dir="$root/lock"
take_lock || exit 1
touch -t 200001010000 "$lock_dir"
if (take_lock); then
  echo 'A second poll took an aged live lock' >&2
  exit 1
else
  test "$?" = 1
fi
release_lock
test ! -e "$lock_dir"
test -f "$lock_dir.flock"

# A separate process exits without cleanup, leaving the new marker behind.
# shellcheck disable=SC2016 # The variables belong to the child Bash.
bash -c 'source "$1"; lock_dir=$2; take_lock' _ "$lifecycle" "$lock_dir"
test -f "$lock_dir/kernel-lock"
take_lock || exit 1
release_lock
test ! -e "$lock_dir"

# A local lock error must fail instead of looking like ordinary contention.
# shellcheck source=src/10-main.sh
source "$(dirname "$0")/../src/10-main.sh"
cache_dir="$root/cache"
lock_dir="$cache_dir/lock"
log_file="$root/log"
lookback_days=3
show_bots=0
mkdir -p "$lock_dir.flock"
gh() {
  touch "$root/api-called"
  return 1
}
fail() {
  echo "$1" >&2
  exit 1
}
if (
  set --
  main "$@"
) > "$root/error" 2>&1; then
  echo 'Poll succeeded despite lock setup failure' >&2
  exit 1
fi
grep -q 'Could not acquire the poll lock' "$root/error"
test ! -e "$root/api-called"
echo 'Pass: live lock lifetime, process exit recovery and lock setup failure'
