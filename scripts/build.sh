#!/bin/bash
# Keep the installed single-file contract while maintaining focused source modules.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
output=$(mktemp)
trap 'rm -f "$output"' EXIT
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
if [ "${1:-}" = --check ]; then
  diff -u "$root/gh-review-notify" "$output"
else
  cat "$output" > "$root/gh-review-notify"
fi
