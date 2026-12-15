# shellcheck shell=bash disable=SC2034,SC2154,SC2329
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
