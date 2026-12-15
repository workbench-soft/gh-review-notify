#!/bin/bash
# Installs gh-review-notify into ~/.local/bin and loads a launchd agent that runs
# it every few minutes and again at each login.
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

check_requirements() {
  [ "$(uname)" = "Darwin" ] || fail "macOS only."
  on_agent_path gh || fail "Install the GitHub CLI with Homebrew first, so the agent finds it: brew install gh"
  PATH=$agent_path gh auth status > /dev/null 2>&1 || fail "Log in first: gh auth login"
  command -v brew > /dev/null || fail "Homebrew is missing: see https://brew.sh"
}

# A tool from mise or ~/bin works in a shell, but the agent can't see it.
on_agent_path() { # command name
  (
    PATH=$agent_path
    command -v "$1" > /dev/null
  )
}

brew_install_missing() { # command name
  on_agent_path "$1" && return
  echo "Installing $1..."
  brew install "$1"
}

# macOS shows no notification from terminal-notifier until LaunchServices knows the app.
register_notifier_app() {
  local app
  app="$(brew --prefix terminal-notifier 2> /dev/null)/terminal-notifier.app"
  [ -d "$app" ] || return 0
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
  open -g "$app" --args -title "gh-review-notify" -message "Installing" > /dev/null 2>&1 || true
}

# The agent of an earlier install can start at any moment, so the new script
# replaces the old one in a single rename, and a failed download leaves it be.
copy_script() (
  mkdir -p "$bin_dir"
  new_script=$(mktemp "$installed_script.XXXXXXXX")
  trap 'rm -f "$new_script"' EXIT
  clone_dir=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2> /dev/null && pwd || echo .)
  if [ -f "$clone_dir/gh-review-notify" ]; then
    cp "$clone_dir/gh-review-notify" "$new_script"
  elif [ -n "$source_url" ]; then
    curl -fsSL "$source_url/gh-review-notify" -o "$new_script"
  else
    PATH=$agent_path gh api -H 'Accept: application/vnd.github.raw' "repos/$github_repo/contents/gh-review-notify" > "$new_script"
  fi
  head -n 1 "$new_script" | grep -qx '#!/bin/bash' || fail "The download of gh-review-notify is not the script. Try again."
  chmod +x "$new_script"
  mv "$new_script" "$installed_script"
)

# XML text must preserve literal filesystem paths, including ampersands.
xml_text() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

# Emit a scalar plist entry. Escape the value, not the XML markup.
plist_entry() { # key, type, value
  local escaped
  escaped=$(xml_text "$3") || return
  printf '\t<key>%s</key>\n\t<%s>%s</%s>\n' "$1" "$2" "$escaped" "$2"
}

# launchd opens stdout and stderr before the script can apply its umask.
prepare_log_file() (
  umask 077
  mkdir -p "$(dirname "$log_file")"
  if [ -L "$log_file" ] || { [ -e "$log_file" ] && [ ! -f "$log_file" ]; }; then
    fail "The notification log must be a regular file: $log_file"
  fi
  touch "$log_file"
  chmod 600 "$log_file"
)

# ProcessType Background lets macOS run the poll at low CPU and disk priority.
write_agent_plist() {
  local script_xml
  script_xml=$(xml_text "$installed_script")
  mkdir -p "$HOME/Library/LaunchAgents"
  {
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
      '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
      '<plist version="1.0">' '<dict>'
    plist_entry Label string "$agent_label"
    printf '\t<key>ProgramArguments</key>\n\t<array>\n\t\t<string>%s</string>\n\t</array>\n' "$script_xml"
    plist_entry StartInterval integer "$poll_seconds"
    plist_entry ProcessType string Background
    printf '\t<key>EnvironmentVariables</key>\n\t<dict>\n'
    plist_entry GH_REVIEW_NOTIFY_DAYS string "$lookback_days"
    plist_entry GH_REVIEW_NOTIFY_BOTS string "$show_bots"
    printf '\t</dict>\n\t<key>RunAtLoad</key>\n\t<true/>\n'
    plist_entry StandardOutPath string "$log_file"
    plist_entry StandardErrorPath string "$log_file"
    printf '</dict>\n</plist>\n'
  } > "$agent_plist"
}

load_agent() {
  launchctl bootout "gui/$(id -u)/$agent_label" 2> /dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$agent_plist"
}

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

check_settings
check_requirements
brew_install_missing jq
brew_install_missing terminal-notifier
register_notifier_app
prepare_log_file
copy_script
write_agent_plist

echo "Reading your pull requests..."
# The agent isn't loaded yet, so the reason prints here and the log stays empty.
"$installed_script" || fail "The first run failed. The reason is above."

load_agent
"$installed_script" --test
print_summary
