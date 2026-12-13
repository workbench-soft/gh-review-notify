#!/bin/bash
# Runs gh-review-notify twice against canned GitHub answers and compares the
# notifications and API calls with expected.txt. Pass --update to rewrite it.
set -euo pipefail

tests=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# shellcheck source=tests/system-path.sh
source "$tests/system-path.sh"
fixture_system_path "$work/system-bin"

# The script pins PATH to the Homebrew folders. The copy uses the stubs and the
# an explicit core-utility allowlist, so no real GitHub or desktop helper can run.
# shellcheck disable=SC2016
sed -e 's|^export PATH=.*|export PATH="$STUBS:$TEST_SYSTEM_BIN"|' \
  -e 's|^log_file=.*|log_file="$TEST_LOG_FILE"|' \
  "$tests/../gh-review-notify" > "$work/gh-review-notify"
# shellcheck disable=SC2016
sed 's|$HOME|$TEST_INSTALL_HOME|g' "$tests/../install.sh" > "$work/install.sh"

export REAL_JQ
REAL_JQ=$(command -v jq)
export STUBS="$tests/stubs"
export XDG_CACHE_HOME="$work/cache"
test_home="$work/home"
export TEST_LOG_FILE="$test_home/Library/Logs/gh-review-notify.log"
export GH_CALLS="$work/calls.txt"
export NOTIFICATIONS="$work/notifications.txt"
export NOW=1761739200 # 2025-10-29T12:00:00Z
unset GH_REVIEW_NOTIFY_DAYS GH_REVIEW_NOTIFY_BOTS

# shellcheck source=tests/preview-text.sh
( source "$tests/preview-text.sh" )

run() { # fixture set, arguments
  : > "$GH_CALLS"
  : > "$NOTIFICATIONS"
  local status=0
  FIXTURES="$tests/fixtures/$1" bash "$work/gh-review-notify" "${@:2}" || status=$?
  echo "exit $status"
  echo "-- gh calls"
  cat "$GH_CALLS"
  echo "-- notifications"
  cat "$NOTIFICATIONS"
}

{
  # shellcheck source=tests/snapshot-events.sh
  source "$tests/snapshot-events.sh"
  # shellcheck source=tests/snapshot-tools.sh
  source "$tests/snapshot-tools.sh"
} > "$work/actual.txt" 2>&1

if [ "${1:-}" = "--update" ]; then
  cp "$work/actual.txt" "$tests/expected.txt"
  echo "Wrote tests/expected.txt"
elif diff -u "$tests/expected.txt" "$work/actual.txt"; then
  echo "Pass"
else
  echo "Fail: the output above differs from tests/expected.txt" >&2
  exit 1
fi
