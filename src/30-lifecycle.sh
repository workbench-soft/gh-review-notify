# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# launchd appends each run's output to the log, and a Mac offline for weeks adds
# 2 lines every 3 minutes. Past 1 MB the log keeps its last 1000 lines. It is
# rewritten in place, since launchd holds it open for appending.
trim_log() {
  [ -f "$log_file" ] && [ "$(wc -c < "$log_file" | tr -d ' ')" -gt 1000000 ] || return 0
  # It runs before the lock, so each run takes its own temp file.
  local trim
  trim=$(mktemp) || return 0
  tail -n 1000 "$log_file" > "$trim" && cat "$trim" > "$log_file"
  rm -f "$trim"
}

# A manual run and the agent take turns, so the same comment can't pop up twice.
# A lock left by a crashed run expires after 15 minutes.
take_lock() {
  find "$lock_dir" -maxdepth 0 -mmin +15 -exec rmdir {} \; 2> /dev/null
  mkdir "$lock_dir" 2> /dev/null
}

# A first run that stops early removes seen.txt, so the next run seeds again
# and the past days don't pop up as new.
# shellcheck disable=SC2329 # the EXIT trap calls it.
clean_up() {
  [ "$seeding" = 1 ] && [ "$finished" = 0 ] && rm -f "$seen_file"
  rm -rf "$work_dir" "$lock_dir"
}
