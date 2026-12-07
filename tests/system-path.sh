# shellcheck shell=bash
# An allowlist keeps installed gh and notification helpers out, even in /usr/bin.
fixture_system_path() {
  local command_name
  mkdir -p "$1"
  for command_name in awk bash cat chmod cp cut date diff find grep head mkdir mktemp mv \
    paste perl rm rmdir sed seq sh sort stat tail touch tr uniq wc; do
    ln -s "$(command -v "$command_name")" "$1/$command_name"
  done
  export TEST_SYSTEM_BIN="$1"
}
