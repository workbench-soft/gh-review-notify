#!/bin/bash
# A failed local grouping write must not report a successful delivery.
set -uo pipefail
# shellcheck source=src/70-notifications.sh
source "$(dirname "$0")/../src/70-notifications.sh"
work_dir=$(mktemp -d) || exit 1
trap 'rm -rf "$work_dir"' EXIT
printf '%s\n' $'https://github.com/acme/api/pull/1#review-1\tapproved' > "$work_dir/fresh.tsv"
notify_each() {
  if [ -s "$1" ]; then
    printf 'individual\n' > "$work_dir/notified"
  fi
}
show_notification() {
  printf 'folded\n' > "$work_dir/notified"
}
subtitle_for() { printf '%s' "$1"; }
from_tsv() { printf '%s' "$1"; }

for output in alone.tsv comments.tsv groups.tsv; do
  mkdir "$work_dir/$output" || exit 1
  if deliver_notifications > "$work_dir/output" 2>&1; then
    echo "Delivery succeeded despite failed write to $output" >&2
    exit 1
  fi
  test ! -e "$work_dir/notified" || exit 1
  test -s "$work_dir/fresh.tsv" || exit 1
  rmdir "$work_dir/$output" || exit 1
done

# Both individual and folded comments must wait for successful row extraction.
seen_file="$work_dir/seen.txt"
for count in 1 4 5; do
  : > "$seen_file"
  : > "$work_dir/fresh.tsv"
  for key in 1 2 3 4 5; do
    [ "$key" -le "$count" ] || break
    printf 'https://github.com/acme/api/pull/1#comment-%s\tcomment\t2026-12-07T00:00:00Z\talice\tapi#1\tbob\ttext\n' "$key" >> "$work_dir/fresh.tsv"
  done
  cp "$work_dir/fresh.tsv" "$work_dir/before" || exit 1
  mkdir "$work_dir/pr-comments.tsv" || exit 1
  if deliver_notifications > "$work_dir/output" 2>&1; then
    echo "Delivery succeeded despite failed extraction of $count comments" >&2
    exit 1
  fi
  test ! -e "$work_dir/notified" || exit 1
  test ! -s "$seen_file" || exit 1
  cmp "$work_dir/before" "$work_dir/fresh.tsv" || exit 1
  rmdir "$work_dir/pr-comments.tsv" || exit 1
  deliver_notifications || exit 1
  test -e "$work_dir/notified" || exit 1
  if [ "$count" -le 4 ]; then
    test "$(cat "$work_dir/notified")" = individual || exit 1
  else
    test "$(cat "$work_dir/notified")" = folded || exit 1
  fi
  rm "$work_dir/notified" "$work_dir/pr-comments.tsv" || exit 1
done
echo 'Pass: failed delivery grouping retains pending events'

# Fail the latest-comment sort or the unique-author sort independently.
sort() {
  case "${1:-}" in
    "$fail_sort"*) return 1 ;;
  esac
  command sort "$@"
}
for fail_sort in -t -u; do
  : > "$seen_file"
  if deliver_notifications > "$work_dir/output" 2>&1; then
    echo "Delivery succeeded despite failed summary sort $fail_sort" >&2
    exit 1
  fi
  test ! -e "$work_dir/notified" || exit 1
  test ! -s "$seen_file" || exit 1
  cmp "$work_dir/before" "$work_dir/fresh.tsv" || exit 1
done
fail_sort=never
deliver_notifications || exit 1
test -e "$work_dir/notified" || exit 1
cut -f1 "$work_dir/fresh.tsv" > "$work_dir/expected-keys" || exit 1
cmp "$work_dir/expected-keys" "$seen_file" || exit 1
echo 'Pass: failed folded summary retains all comment keys for retry'
