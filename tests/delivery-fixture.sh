# shellcheck shell=bash disable=SC2034,SC2329
# Shared isolated fixture: no real GitHub CLI, desktop helper or user log is used.
set -euo pipefail
tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# shellcheck source=tests/system-path.sh
source "$tests/system-path.sh"
fixture_system_path "$work/system-bin"
mkdir "$work/stubs"
cp "$tests/stubs/"* "$work/stubs/"
export BASE_STUBS="$tests/stubs" STUBS="$work/stubs"
export REAL_JQ
REAL_JQ=$(command -v jq)
export XDG_CACHE_HOME="$work/cache" DELIVERY_TEST_LOG="$work/log"
export GH_CALLS="$work/calls" NOTIFICATIONS="$work/notifications" NOW=1761739200
unset GH_REVIEW_NOTIFY_DAYS GH_REVIEW_NOTIFY_BOTS
# shellcheck disable=SC2016 # Variables expand only when the isolated script runs.
sed -e 's|^export PATH=.*|export PATH="$STUBS:$TEST_SYSTEM_BIN"|' \
  -e 's|^log_file=.*|log_file="$DELIVERY_TEST_LOG"|' \
  "$tests/../gh-review-notify" > "$work/notify"
cat > "$STUBS/terminal-notifier" << 'STUB'
#!/bin/bash
case "${NOTIFIER_MODE:-ok}" in
  fail) exit 1 ;;
  groups) [[ "$*" != *"new comments"* ]] || exit 1 ;;
esac
exec "$BASE_STUBS/terminal-notifier" "$@"
STUB
chmod +x "$STUBS/terminal-notifier"
cat > "$STUBS/launchctl" << 'STUB'
#!/bin/bash
exit 0
STUB
chmod +x "$STUBS/launchctl"
run() {
  : > "$GH_CALLS"
  : > "$NOTIFICATIONS"
  result=0
  FIXTURES="$tests/fixtures/$1" bash "$work/notify" "${@:2}" > "$work/output" 2>&1 || result=$?
}
check() { "$@" || {
  echo "Failed: $*" >&2
  cat "$work/output" >&2
  exit 1
}; }
pending="$XDG_CACHE_HOME/gh-review-notify/pending.tsv"
seen="$XDG_CACHE_HOME/gh-review-notify/seen.txt"
