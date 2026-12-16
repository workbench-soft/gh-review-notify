# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# Stock macOS leaves ~/.local/bin off PATH, and then only the full path runs the script.
print_summary() {
  local run=gh-review-notify path_hint=""
  if [ "$(command -v gh-review-notify 2> /dev/null)" != "$installed_script" ]; then
    printf -v run '%q' "$installed_script"
    path_hint="
To run it by name, add this line to ~/.zshrc and open a new terminal:
  export PATH=\"\$HOME/.local/bin:\$PATH\""
  fi
  cat << TEXT

Installed.
  script   $installed_script
  agent    $agent_plist, every ${poll_seconds}s, starts again at login
  log      $log_file

A test notification should be on screen. If it is missing, switch on
System Settings > Notifications > terminal-notifier, then run:
  $run --test
$path_hint
TEXT
}

check_requirements() {
  [ "$(uname)" = "Darwin" ] || fail "macOS only."
  on_agent_path gh || fail "Install the GitHub CLI with Homebrew first, so the agent finds it: brew install gh"
  PATH=$agent_path gh auth status > /dev/null 2>&1 || fail "Log in first: gh auth login"
  command -v brew > /dev/null || fail "Homebrew is missing: see https://brew.sh"
}

check_settings
check_requirements
brew_install_missing jq
brew_install_missing terminal-notifier
# macOS shows no notification from terminal-notifier until LaunchServices knows the app.
app="$(brew --prefix terminal-notifier 2> /dev/null)/terminal-notifier.app"
if [ -d "$app" ]; then
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
  open -g "$app" --args -title "gh-review-notify" -message "Installing" > /dev/null 2>&1 || true
fi
prepare_log_file
copy_script
write_agent_plist

echo "Reading your pull requests..."
# The agent isn't loaded yet, so the reason prints here and the log stays empty.
"$installed_script" || fail "The first run failed. The reason is above."

launchctl bootout "gui/$(id -u)/$agent_label" 2> /dev/null || true
launchctl bootstrap "gui/$(id -u)" "$agent_plist"
"$installed_script" --test
print_summary
