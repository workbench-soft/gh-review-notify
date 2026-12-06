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

# A crashed poll's empty expired lock is recoverable.
touch -t 200001010000 "$lock_dir"
take_lock || exit 1
test -d "$lock_dir"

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
echo 'Pass: poll lock exclusion, expired lock recovery and seed cleanup'
