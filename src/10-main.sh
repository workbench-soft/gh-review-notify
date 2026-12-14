# shellcheck shell=bash disable=SC2034,SC2154,SC2329
main() {
  if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ -z "$1" ]; }; then
    print_usage >&2
    exit 2
  fi
  case "${1:-}" in
    --test)
      send_test_notification
      exit 0
      ;;
    --status)
      print_status
      exit 0
      ;;
    -h | --help)
      print_usage
      exit 0
      ;;
    "") ;;
    *)
      echo "Unknown option: $1" >&2
      print_usage >&2
      exit 2
      ;;
  esac

  trim_log
  # launchd gives the agent the PATH above, not the one of your shell.
  command -v gh > /dev/null || fail "gh is not in /opt/homebrew/bin or /usr/local/bin, where the agent looks. Install it with: brew install gh"
  command -v jq > /dev/null || fail "jq is not in /opt/homebrew/bin or /usr/local/bin, where the agent looks. Install it with: brew install jq"
  # A bad value would reach date and gh, and the run would blame GitHub.
  case "$lookback_days" in '' | *[!0-9]* | 0) fail "GH_REVIEW_NOTIFY_DAYS takes whole days, such as 3." ;; esac
  case "$show_bots" in 0 | 1) ;; *) fail "GH_REVIEW_NOTIFY_BOTS takes 0 or 1." ;; esac

  # umask covers new files only, so an older install gets its folder closed here.
  if ! mkdir -p "$cache_dir" || ! chmod 700 "$cache_dir"; then
    fail "Could not prepare the private cache directory."
  fi
  take_lock || {
    if [ "$?" = 1 ]; then exit 0; fi
    fail "Could not acquire the poll lock."
  }
  work_dir=$(mktemp -d) || {
    release_lock
    fail "Could not create the temporary poll workspace."
  }
  seeding=0
  finished=0
  trap clean_up EXIT
  if [ ! -f "$seen_file" ]; then
    seeding=1
    : > "$seen_file" || fail "Could not initialize notification history."
  fi

  events_file="$work_dir/events.tsv"
  : > "$events_file" || fail "Could not initialize the poll event file."
  touch "$updated_cache" "$requests_cache" "$pending_file" || fail "Could not initialize the poll cache files."

  # The search date and API timestamp share one UTC cutoff, including at midnight.
  since_time=$(date -u -v-"${lookback_days}"d +%Y-%m-%dT%H:%M:%SZ) || fail "Could not calculate the start of the lookback window."
  since_date=${since_time%%T*}
  if ! my_login=$(gh api user --jq .login) || [ -z "$my_login" ]; then
    fail "Could not read your GitHub login. Check the network, or run gh auth login."
  fi

  # A failed search would read as "no PRs" and wipe the caches. On the first run
  # any failed call would leave events unseen, and the next run would show them.
  poll_partial=0
  if ! list_involved_prs || ! collect_review_requests || ! collect_pr_events; then
    fail "A GitHub call failed. The next run tries again."
  fi
  prepare_pending
  # Cache only events already durable in the pending queue.
  mv "$work_dir/next-updated.tsv" "$updated_cache" || fail "Could not save the PR cache."
  mv "$work_dir/request-scopes.tsv" "$requests_cache" || fail "Could not save the request cache."
  delivery_status=0
  if [ "$seeding" = 0 ]; then
    deliver_notifications || delivery_status=1
    save_pending || fail "Could not save pending notifications. The next run tries again."
  fi

  # Keep acknowledged keys: GitHub may return an old event again on a changed PR.
  [ "$seeding" = 1 ] && echo "Seeded $(wc -l < "$seen_file" | tr -d ' ') past events. Only new ones will pop up."
  finished=1
  if [ -f "$work_dir/search-limited" ]; then poll_partial=1; fi
  record_poll_status || fail "Could not save the completed poll status."
  exit "$delivery_status"
}
