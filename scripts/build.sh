#!/bin/bash
# Keep the installed single-file contract while maintaining focused source modules.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
output="$work/gh-review-notify"
installer_output="$work/install.sh"
{
  printf '%s\n' '#!/bin/bash' '# Generated from src/*.sh by scripts/build.sh; edit those modules.'
  for part in "$root"/src/*.sh; do
    # Module-only global declarations are checked together in the generated bundle.
    sed '/^# shellcheck shell=bash disable=SC2034,SC2154,SC2329$/d' "$part"
    printf '\n'
  done
  # shellcheck disable=SC2016 # Forward arguments in the generated script, not the builder.
  printf 'main "$@"\n'
} > "$output"
{
  printf '%s\n' '#!/bin/bash' '# Generated from installer/*.sh by scripts/build.sh; edit those modules.'
  separator=""
  for part in "$root"/installer/*.sh; do
    printf '%s' "$separator"
    sed '/^# shellcheck shell=bash disable=SC2034,SC2154,SC2329$/d' "$part"
    separator=$'\n'
  done
} > "$installer_output"
if [ "${1:-}" = --check ]; then
  diff -u "$root/gh-review-notify" "$output"
  diff -u "$root/install.sh" "$installer_output"
else
  cat "$output" > "$root/gh-review-notify"
  cat "$installer_output" > "$root/install.sh"
fi
