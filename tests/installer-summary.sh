#!/bin/bash
# Check the printed recovery command without installing or loading an agent.
set -euo pipefail

tests=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

home="$work/home & 'review' \$test"
script="$home/.local/bin/gh-review-notify"
mkdir -p "$(dirname "$script")"
# shellcheck disable=SC2016
printf '%s\n' '#!/bin/bash' 'printf "%s\n" "$0" "$@"' > "$script"
chmod +x "$script"

# Keep the real installer functions, but replace the installation entry point.
sed '/^check_settings$/,$d' "$tests/../install.sh" > "$work/installer-functions.sh"
# shellcheck disable=SC2016
printf '%s\n' '"$@"' >> "$work/installer-functions.sh"

summary_command() {
  HOME="$home" PATH="$1" "$BASH" "$work/installer-functions.sh" print_summary |
    sed -n 's/^  \(.* --test\)$/\1/p'
}

command=$(summary_command /usr/bin:/bin)
expected=$(printf '%s\n' "$script" --test)
[ "$(PATH=/usr/bin:/bin "$BASH" -c "$command")" = "$expected" ]
if [ "$(uname)" = Darwin ]; then
  [ "$(PATH=/usr/bin:/bin /bin/zsh -fc "$command")" = "$expected" ]
fi

[ "$(summary_command "$home/.local/bin:/usr/bin:/bin")" = 'gh-review-notify --test' ]
echo "Installer summary command preserves special paths."

# A stale staging symlink must not redirect the installer write.
printf '%s\n' 'keep this file' > "$work/sentinel"
ln -s "$work/sentinel" "$script.new"
printf '%s\n' '#!/bin/bash' '# replacement' > "$work/gh-review-notify"
HOME="$home" "$BASH" "$work/installer-functions.sh" copy_script
cmp "$work/gh-review-notify" "$script"
[ "$(cat "$work/sentinel")" = 'keep this file' ]
[ -L "$script.new" ]
[ -x "$script" ]

# Invalid input keeps the installed script and leaves no temporary file.
cp "$script" "$work/expected-script"
printf '%s\n' 'invalid' > "$work/gh-review-notify"
if HOME="$home" "$BASH" "$work/installer-functions.sh" copy_script > "$work/failure.log" 2>&1; then
  echo "Invalid installer source was accepted." >&2
  exit 1
fi
cmp "$work/expected-script" "$script"
shopt -s nullglob
leftovers=("$script".????????)
[ "${#leftovers[@]}" -eq 0 ]
echo "Installer staging protects existing files and cleans up failures."

# launchd must find a private log even with a permissive installer umask.
log="$home/Library/Logs/gh-review-notify.log"
prepare_log() (
  umask 022
  HOME="$home" "$BASH" "$work/installer-functions.sh" prepare_log_file
)

assert_private_log() {
  [ -f "$log" ]
  [ ! -L "$log" ]
  if [ "$(uname)" = Darwin ]; then
    [ "$(stat -f '%Lp' "$log")" = 600 ]
  else
    [ "$(stat -c '%a' "$log")" = 600 ]
  fi
}

prepare_log
assert_private_log
printf '%s\n' 'existing log entry' > "$log"
chmod 644 "$log"
prepare_log
assert_private_log
[ "$(cat "$log")" = 'existing log entry' ]

rm "$log"
ln -s "$work/sentinel" "$log"
if prepare_log > "$work/failure.log" 2>&1; then
  echo "A symlink was accepted as a notification log." >&2
  exit 1
fi
[ "$(cat "$work/sentinel")" = 'keep this file' ]
[ -L "$log" ]

rm "$log"
mkdir "$log"
if prepare_log > "$work/failure.log" 2>&1; then
  echo "A directory was accepted as a notification log." >&2
  exit 1
fi
echo "Installer prepares a private regular notification log."
