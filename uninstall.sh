#!/bin/bash
# Stops the launchd agent and deletes everything install.sh put on the Mac.
set -uo pipefail

agent_label=io.github.gh-review-notify

launchctl bootout "gui/$(id -u)/$agent_label" 2> /dev/null
status=0
rm -f "$HOME/Library/LaunchAgents/$agent_label.plist" || status=1
rm -f "$HOME/.local/bin/gh-review-notify" "$HOME/.local/bin/gh-review-notify.new" || status=1
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/gh-review-notify" || status=1
rm -f "$HOME/Library/Logs/gh-review-notify.log" || status=1
[ "$status" -eq 0 ] || exit "$status"

echo "Removed. terminal-notifier and jq are still installed: brew uninstall them if you want."
