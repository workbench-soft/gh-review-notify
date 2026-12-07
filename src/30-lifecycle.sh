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

# FD 9 holds the kernel lock until the poll (and inherited descriptors) exits.
# Never unlink the lock file: contenders must always open the same inode.
take_lock() {
  local status
  exec 9>> "$lock_dir.flock" || return 2
  # shellcheck disable=SC2016 # Perl reads its own error variable.
  perl -MFcntl=:flock -MErrno=EAGAIN,EWOULDBLOCK -e '
    exit 0 if flock(STDIN, LOCK_EX | LOCK_NB);
    exit(($! == EAGAIN || $! == EWOULDBLOCK) ? 1 : 2);
  ' <&9 || {
    status=$?
    exec 9>&-
    if [ "$status" = 1 ]; then return 1; fi
    return 2
  }

  # New-format markers are only recovered under the kernel lock. An empty
  # legacy directory retains the previous expiry rule for upgrades.
  if [ -f "$lock_dir/kernel-lock" ]; then return 0; fi
  find "$lock_dir" -maxdepth 0 -mmin +15 -exec rmdir {} \; 2> /dev/null
  if ! mkdir "$lock_dir" 2> /dev/null; then
    exec 9>&-
    if [ -d "$lock_dir" ]; then return 1; fi
    return 2
  fi
  if ! : > "$lock_dir/kernel-lock"; then
    rmdir "$lock_dir"
    exec 9>&-
    return 2
  fi
}

release_lock() {
  rm -f "$lock_dir/kernel-lock"
  rmdir "$lock_dir"
  exec 9>&-
}

# A first run that stops early removes seen.txt, so the next run seeds again
# and the past days don't pop up as new.
# shellcheck disable=SC2329 # the EXIT trap calls it.
clean_up() {
  [ "$seeding" = 1 ] && [ "$finished" = 0 ] && rm -f "$seen_file"
  rm -rf "$work_dir"
  release_lock
}
