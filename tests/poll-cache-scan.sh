#!/bin/bash
# A steady poll should read the timestamp cache once.
set -euo pipefail
# shellcheck source=src/50-events.sh
source "$(dirname "$0")/../src/50-events.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
updated_cache="$work_dir/cache.tsv"
events_file="$work_dir/events.tsv"
updated=2026-12-06T00:00:00Z
seeding=0
poll_partial=0
touch "$work_dir/asked-me.tsv" "$events_file"

awk() {
  printf '.\n' >> "$work_dir/awk-calls"
  command awk "$@"
}

gh() {
  return 1
}

for ((number = 1; number <= 128; number++)); do
  url="https://github.com/example/repo/pull/$number"
  printf '%s\t%s\t%s\t%s\n' "$url" title "$updated" me >> "$work_dir/involved.tsv"
  printf '%s\t%s\n' "$url" "$updated" >> "$updated_cache"
done

collect_pr_events
test "$poll_partial" = 0
test ! -s "$events_file"
test "$(wc -l < "$work_dir/awk-calls" | tr -d ' ')" = 1
test "$(wc -l < "$work_dir/next-updated.tsv" | tr -d ' ')" = 128
echo 'Pass: 128 unchanged PRs use one cache scan'
