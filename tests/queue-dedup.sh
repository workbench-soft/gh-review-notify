#!/bin/bash
# Exercise the queue directly, without GitHub or a desktop notification helper.
set -euo pipefail
# shellcheck source=src/60-queue.sh
source "$(dirname "$0")/../src/60-queue.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
seen_file="$work_dir/seen.txt"
pending_file="$work_dir/pending.tsv"
events_file="$work_dir/events.tsv"
seeding=0
fail() {
  echo "$1" >&2
  exit 1
}

printf '%s\n' acknowledged > "$seen_file"
printf '%s\n' $'pending\toriginal payload' $'pending\tduplicate' \
  $'acknowledged\told payload' > "$pending_file"
printf '%s\n' $'pending\trefetched payload' $'new\tfirst payload' \
  $'new\tduplicate' $'acknowledged\trefetched payload' > "$events_file"
printf '%s\n' $'pending\toriginal payload' $'new\tfirst payload' > "$work_dir/expected.tsv"

prepare_pending
cmp "$work_dir/expected.tsv" "$work_dir/fresh.tsv"
cmp "$work_dir/expected.tsv" "$pending_file"

# A successful delivery acknowledges just that key; the other event survives a retry.
printf '%s\n' pending >> "$seen_file"
save_pending
printf '%s\n' $'new\tfirst payload' > "$work_dir/expected.tsv"
cmp "$work_dir/expected.tsv" "$pending_file"
prepare_pending
cmp "$work_dir/expected.tsv" "$work_dir/fresh.tsv"
cmp "$work_dir/expected.tsv" "$pending_file"
echo 'Pass: queue deduplication, persisted payload precedence and partial acknowledgement'
