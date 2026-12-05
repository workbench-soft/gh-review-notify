# shellcheck shell=bash disable=SC2034,SC2154,SC2329
from_tsv() { # text from a TSV row
  printf '%s' "$1" | sed 's/\\\\/\\/g'
}

show_notification() { # title, subtitle, message, url
  if command -v terminal-notifier > /dev/null; then
    terminal-notifier -title "$1" -subtitle "$2" -message "$3" -open "$4" -group "$4" -sound Glass > /dev/null 2>&1
  else
    osascript -e "display notification $(applescript_text "$3") with title $(applescript_text "$1") subtitle $(applescript_text "$2")" > /dev/null 2>&1
  fi
}

# Wraps text in double quotes for AppleScript, with a backslash in front of each
# backslash and double quote inside.
applescript_text() { # text
  printf '"%s"' "$(printf '%s' "$1" | sed 's/[\\"]/\\&/g')"
}

kind_label() { # event kind
  case "$1" in
    approved) echo "✅ Approved" ;;
    changes) echo "⛔️ Changes requested" ;;
    request) echo "👀 Review requested" ;;
    review) echo "📝 Review" ;;
    *) echo "💬 Comment" ;;
  esac
}

# "alice · your PR · 14:32": who acted, whose PR it is, and when.
subtitle_for() { # who, PR author, ISO 8601 UTC time
  local whose time
  case "$2" in
    "") whose="" ;;
    "$my_login") whose="your PR" ;;
    *) whose="$2's PR" ;;
  esac
  time=$(short_time "$3")
  printf '%s%s%s' "$1" "${whose:+ · $whose}" "${time:+ · $time}"
}

# Local time for today, with the date in front for an older day.
short_time() { # ISO 8601 UTC time
  local epoch
  epoch=$(date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$1" +%s 2> /dev/null) || return 0
  if [ "$(date -r "$epoch" +%F)" = "$(date +%F)" ]; then
    date -r "$epoch" +%H:%M
  else
    date -r "$epoch" '+%b %-d, %H:%M'
  fi
}

# Sets pr_repo (owner/name), pr_number and pr_ref (name#number).
parse_pr_url() { # PR url
  local path=${1#https://github.com/}
  pr_repo=${path%/pull/*}
  pr_number=${path##*/}
  pr_ref="${pr_repo#*/}#$pr_number"
}

cached_value() { # file, url, column
  awk -F'\t' -v u="$2" -v c="$3" '$1 == u { print $c; exit }' "$1"
}
