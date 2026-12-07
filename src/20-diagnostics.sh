# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# The log gets a line each failed run, and the time tells when the trouble began.
fail() { # message
  echo "$(date '+%F %T') $1" >&2
  exit 1
}

print_usage() {
  cat << TEXT
Usage: gh-review-notify [--status | --test | --help]

With no option it checks GitHub once and shows each new review and comment.
The launchd agent runs it every few minutes, so you rarely need to.

  --status  the agent, your account, the last run and the settings
  --test    sends a test notification
  --help    this text
TEXT
}

send_test_notification() {
  show_notification "gh-review-notify" "$(date +%H:%M)" "Notifications are working" "https://github.com/notifications" ||
    fail "Notification helper failed. Check terminal-notifier or osascript, then try --test again."
  echo "Sent a test notification. Nothing on screen means macOS is blocking it:"
  echo "System Settings > Notifications > terminal-notifier > Allow notifications."
}

print_status() {
  local agent
  # launchctl list prints the PID, or "-" while the agent waits for its next run.
  if ! agent=$(launchctl list 2> /dev/null | awk '$3 == "io.github.gh-review-notify" {
    print ($1 == "-" ? "loaded, waiting for the next run" : "running now") ", last exit code " $2 }'); then
    agent="status unavailable (launchctl query failed)"
  fi
  echo "agent:    ${agent:-not loaded, run install.sh}"
  echo "account:  $(gh api user --jq .login 2> /dev/null || echo 'none, gh is offline or logged out')"
  echo "last completed poll: $(cat "$cache_dir/last-poll.txt" 2> /dev/null || echo 'not recorded yet')"
  echo "seen:     $( (wc -l 2> /dev/null < "$seen_file" || echo 0) | tr -d ' ') events, looking $lookback_days days back, bots=$show_bots"
  echo "pending:  $( (wc -l 2> /dev/null < "$pending_file" || echo 0) | tr -d ' ') events waiting for notification delivery"
  echo "log:      $log_file"
}

# Record only a poll that reached the end of cache and delivery processing.
record_poll_status() {
  local outcome when
  case "$poll_partial:$delivery_status" in
    0:0) outcome=complete ;;
    1:0) outcome=partial ;;
    0:1) outcome="delivery pending" ;;
    1:1) outcome="partial; delivery pending" ;;
  esac
  when=$(date '+%F %T') || return 1
  printf '%s (%s)\n' "$when" "$outcome" > "$work_dir/poll-status" &&
    mv "$work_dir/poll-status" "$cache_dir/last-poll.txt"
}
