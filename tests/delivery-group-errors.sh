#!/bin/bash
# A failed local grouping write must not report a successful delivery.
set -uo pipefail
# shellcheck source=src/70-notifications.sh
source "$(dirname "$0")/../src/70-notifications.sh"
work_dir=$(mktemp -d) || exit 1
trap 'rm -rf "$work_dir"' EXIT
printf '%s\n' $'https://github.com/acme/api/pull/1#review-1\tapproved' > "$work_dir/fresh.tsv"
notify_each() {
  touch "$work_dir/notified"
}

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
echo 'Pass: failed delivery grouping retains pending events'
