# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# Persist payloads before delivery: updatedAt may never change again after a failed helper.
prepare_pending() {
  awk -F'\t' -v seen="$seen_file" '
    FILENAME == seen { known[$0]; next }
    $1 == "" || $1 in known { next }
    { known[$1]; print }
  ' "$seen_file" "$pending_file" "$events_file" > "$work_dir/fresh.tsv" ||
    fail "Could not prepare pending notifications."
  if [ "$seeding" = 1 ]; then
    cut -f1 "$work_dir/fresh.tsv" >> "$seen_file" || fail "Could not seed past events."
  fi
  save_pending || fail "Could not save pending notifications. No notifications were sent."
}

# Atomic replacement leaves undelivered rows available after a crash or helper error.
save_pending() {
  awk -F'\t' -v seen="$seen_file" '
    FILENAME == seen { known[$0]; next }
    $1 != "" && !($1 in known) { print }
  ' "$seen_file" "$work_dir/fresh.tsv" > "$pending_file.next" &&
    mv "$pending_file.next" "$pending_file"
}

delivery_failed() {
  echo "$(date '+%F %T') Notification helper failed for $1. Kept pending for the next check." >&2
}
