# shellcheck shell=bash disable=SC2034,SC2154,SC2329
set -euo pipefail

# Outside a clone the files come through gh, which the tool needs anyway.
github_repo=workbench-soft/gh-review-notify
source_url=${GH_REVIEW_NOTIFY_SRC:-}
agent_label=io.github.gh-review-notify
poll_seconds=${GH_REVIEW_NOTIFY_INTERVAL:-180}
lookback_days=${GH_REVIEW_NOTIFY_DAYS:-3}
show_bots=${GH_REVIEW_NOTIFY_BOTS:-0}
bin_dir="$HOME/.local/bin"
installed_script="$bin_dir/gh-review-notify"
agent_plist="$HOME/Library/LaunchAgents/$agent_label.plist"
log_file="$HOME/Library/Logs/gh-review-notify.log"
# The PATH line of gh-review-notify. launchd gives the agent no shell PATH.
agent_path="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

fail() {
  echo "$1" >&2
  exit 1
}

# The values go into the agent plist as they are, and a bad one breaks the agent.
check_settings() {
  whole_number "$poll_seconds" || fail "GH_REVIEW_NOTIFY_INTERVAL takes whole seconds, such as 180."
  whole_number "$lookback_days" || fail "GH_REVIEW_NOTIFY_DAYS takes whole days, such as 3."
  case "$show_bots" in 0 | 1) ;; *) fail "GH_REVIEW_NOTIFY_BOTS takes 0 or 1." ;; esac
}

whole_number() { # value
  case "$1" in '' | *[!0-9]*) return 1 ;; esac
  [ "$1" -gt 0 ]
}
