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
