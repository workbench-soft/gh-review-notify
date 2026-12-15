# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# A tool from mise or ~/bin works in a shell, but the agent can't see it.
on_agent_path() ( # command name
  PATH=$agent_path
  command -v "$1" > /dev/null
)

brew_install_missing() { # command name
  on_agent_path "$1" && return
  echo "Installing $1..."
  brew install "$1"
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
