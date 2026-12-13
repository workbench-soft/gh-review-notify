#!/bin/bash
# Verify poll exclusion and cleanup without GitHub or a desktop helper.
set -euo pipefail
# shellcheck source=src/30-lifecycle.sh
source "$(dirname "$0")/../src/30-lifecycle.sh"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
lock_dir="$root/lock"
seen_file="$root/seen.txt"
work_dir="$root/work"

# Match main's conditional acquisition, including the first missing lock.
take_lock || exit 1
if (take_lock); then
  echo 'A competing poll acquired a fresh lock' >&2
  exit 1
fi
test -d "$lock_dir"

# A crashed legacy poll's empty expired lock is recoverable.
release_lock
mkdir "$lock_dir"
touch -t 200001010000 "$lock_dir"
take_lock || exit 1
test -d "$lock_dir"
release_lock

check_cleanup() {
  seeding=$1
  finished=$2
  mkdir -p "$work_dir" "$lock_dir"
  printf '%s\n' acknowledged > "$seen_file"
  clean_up
  test ! -e "$work_dir"
  test ! -e "$lock_dir"
  if [ "$seeding" = 1 ] && [ "$finished" = 0 ]; then
    test ! -e "$seen_file"
  else
    test "$(cat "$seen_file")" = acknowledged
  fi
}

check_cleanup 1 0
check_cleanup 1 1
check_cleanup 0 0
# A failed allocation must not enter the poll or touch existing cache data.
# shellcheck source=src/10-main.sh
source "$(dirname "$0")/../src/10-main.sh"
cache_dir="$root/cache"
log_file="$root/log"
updated_cache="$root/updated.tsv"
requests_cache="$root/requests.tsv"
pending_file="$root/pending.tsv"
lookback_days=3
show_bots=0
for cache in "$updated_cache" "$requests_cache" "$pending_file"; do
  printf '%s\n' preserved > "$cache"
done
mkdir "$root/failed-work"
if (
  # Return a sandbox path so a regression cannot write outside the test.
  mktemp() {
    printf '%s\n' "$root/failed-work"
    return 1
  }
  gh() {
    touch "$root/api-called"
    return 1
  }
  fail() {
    echo "$1" >&2
    exit 1
  }
  set --
  main "$@"
) > "$root/error" 2>&1; then
  echo 'Poll succeeded despite failed workspace allocation' >&2
  exit 1
fi
grep -q 'Could not create the temporary poll workspace' "$root/error"
test ! -e "$root/api-called"
test ! -e "$lock_dir"
test -d "$root/failed-work"
test ! -e "$root/failed-work/events.tsv"
test "$(cat "$seen_file")" = acknowledged
for cache in "$updated_cache" "$requests_cache" "$pending_file"; do
  test "$(cat "$cache")" = preserved
done
take_lock || exit 1
release_lock
echo 'Pass: poll lock, seed cleanup and workspace allocation failure'
