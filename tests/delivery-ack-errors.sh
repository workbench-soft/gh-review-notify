#!/bin/bash
# Stop sending after an acknowledgement write fails, but retry helper failures.
set -euo pipefail
# shellcheck source=src/70-notifications.sh
source "$(dirname "$0")/../src/70-notifications.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
seen_file="$work_dir/seen.txt"
calls="$work_dir/calls"
mode=ack

kind_label() { printf '%s' "$1"; }
subtitle_for() { printf '%s' "$1"; }
from_tsv() { printf '%s' "$1"; }
delivery_failed() { :; }
show_notification() {
  printf '%s\n' "$4" >> "$calls"
  if [ "$(wc -l < "$calls" | tr -d ' ')" = 1 ]; then
    case "$mode" in
      ack)
        rm "$seen_file"
        mkdir "$seen_file"
        ;;
      helper) return 1 ;;
    esac
  fi
}

row() {
  printf 'https://github.com/acme/api/pull/%s#event-%s\t%s\t2026-12-07T00:00:00Z\talice\tapi#%s\tbob\ttext\n' "$1" "$2" "$3" "$1"
}

for kind in approved comment folded; do
  : > "$seen_file"
  : > "$calls"
  {
    if [ "$kind" = folded ]; then
      for id in 1 2 3 4 5; do row 1 "$id" comment; done
    else
      row 1 1 "$kind"
      row 1 2 "$kind"
    fi
    row 2 1 comment
  } > "$work_dir/fresh.tsv"
  cp "$work_dir/fresh.tsv" "$work_dir/before"
  mode=ack
  if deliver_notifications 2> "$work_dir/error"; then
    echo 'Delivery succeeded despite failed acknowledgement' >&2
    exit 1
  fi
  test "$(wc -l < "$calls" | tr -d ' ')" = 1
  cmp "$work_dir/before" "$work_dir/fresh.tsv"
  rmdir "$seen_file"
  : > "$seen_file"
  : > "$calls"
  mode=retry
  deliver_notifications
  cut -f1 "$work_dir/fresh.tsv" > "$work_dir/expected"
  cmp "$work_dir/expected" "$seen_file"
  # A helper failure is not an acknowledgement failure: later groups proceed.
  : > "$seen_file"
  : > "$calls"
  mode=helper
  if deliver_notifications; then exit 1; fi
  grep -q 'pull/2#event-1' "$seen_file"
done
echo 'Pass: acknowledgement failures stop delivery without discarding events'
