#!/bin/bash
# Exercise removal with isolated home and cache paths, without a real launch agent.
set -euo pipefail

tests=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
export XDG_CACHE_HOME="$work/cache"
export REAL_RM
REAL_RM=$(command -v rm)
export FAIL_REMOVE="$HOME/.local/bin/gh-review-notify"
mkdir -p "$work/bin" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs" \
  "$HOME/.local/bin" "$XDG_CACHE_HOME/gh-review-notify"
touch "$HOME/Library/LaunchAgents/io.github.gh-review-notify.plist" \
  "$FAIL_REMOVE" "$HOME/Library/Logs/gh-review-notify.log"

cat > "$work/bin/launchctl" << 'STUB'
#!/bin/bash
# An already unloaded agent must not prevent cleanup.
exit 1
STUB
cat > "$work/bin/rm" << 'STUB'
#!/bin/bash
for arg in "$@"; do
  if [ -n "$FAIL_REMOVE" ] && [ "$arg" = "$FAIL_REMOVE" ]; then
    echo "cannot remove $arg" >&2
    exit 1
  fi
done
exec "$REAL_RM" "$@"
STUB
chmod +x "$work/bin/launchctl" "$work/bin/rm"

run_uninstall() {
  PATH="$work/bin:$PATH" bash "$tests/../uninstall.sh"
}

status=0
output=$(run_uninstall 2>&1) || status=$?
[ "$status" -eq 1 ]
case "$output" in
  *"Removed."*) exit 1 ;;
esac
[ -f "$FAIL_REMOVE" ]
[ ! -e "$HOME/Library/LaunchAgents/io.github.gh-review-notify.plist" ]
[ ! -e "$HOME/Library/Logs/gh-review-notify.log" ]
[ ! -e "$XDG_CACHE_HOME/gh-review-notify" ]

export FAIL_REMOVE=""
output=$(run_uninstall)
case "$output" in
  "Removed."*) ;;
  *) exit 1 ;;
esac
[ ! -e "$HOME/.local/bin/gh-review-notify" ]
# A repeated removal succeeds when there are no files left.
run_uninstall > /dev/null
