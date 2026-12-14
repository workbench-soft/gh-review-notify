# shellcheck shell=bash disable=SC2034,SC2154
# A run that finds the lock of another run stops quietly and leaves it be.
mkdir "$XDG_CACHE_HOME/gh-review-notify/lock"
echo "== a run while another holds the lock"
run next
rmdir "$XDG_CACHE_HOME/gh-review-notify/lock"

# gh outside the Homebrew folders is missing for the agent, whatever the shell finds.
mkdir "$work/no-gh-stubs"
cp "$STUBS"/* "$work/no-gh-stubs/"
rm "$work/no-gh-stubs/gh"
echo "== gh missing"
STUBS="$work/no-gh-stubs" run next

# An empty PATH stops install.sh at its macOS check if a bad value gets past.
for setting in GH_REVIEW_NOTIFY_INTERVAL=3m GH_REVIEW_NOTIFY_DAYS=0 GH_REVIEW_NOTIFY_BOTS=yes; do
  echo "== install.sh, $setting"
  env -i TEST_INSTALL_HOME="$work/home" PATH=/nonexistent "$setting" "$BASH" "$work/install.sh" || echo "exit $?"
done

# An authenticated shell gh must not hide an unauthenticated background gh.
mkdir "$work/install-shell-bin" "$work/install-agent-bin" "$work/install-checks"
printf '%s\n' '#!/bin/bash' 'echo Darwin' > "$work/install-shell-bin/uname"
printf '%s\n' '#!/bin/bash' 'exit 0' > "$work/install-shell-bin/brew"
# shellcheck disable=SC2016
printf '%s\n' '#!/bin/bash' 'case "$1" in auth) exit "$SHELL_GH_STATUS";; api) printf "%s\n" "#!/bin/bash" "# shell download";; *) exit 2;; esac' > "$work/install-shell-bin/gh"
# shellcheck disable=SC2016
printf '%s\n' '#!/bin/bash' 'case "$1" in auth) exit "$AGENT_GH_STATUS";; api) printf "%s\n" "#!/bin/bash" "# agent download";; *) exit 2;; esac' > "$work/install-agent-bin/gh"
chmod +x "$work/install-shell-bin/"* "$work/install-agent-bin/"*
# Run just the installer functions without touching launchd or the real home.
# shellcheck disable=SC2016
sed -e 's|^agent_path=.*|agent_path="$TEST_AGENT_BIN"|' \
  -e '/^check_settings$/,$d' "$work/install.sh" > "$work/install-checks/install.sh"
# shellcheck disable=SC2016
printf '%s\n' '"$@"' >> "$work/install-checks/install.sh"
installer_check() {
  TEST_INSTALL_HOME="$work/installer-home" TEST_AGENT_BIN="$work/install-agent-bin" \
    SHELL_GH_STATUS="$1" AGENT_GH_STATUS="$2" GH_REVIEW_NOTIFY_SRC='' \
    PATH="$work/install-shell-bin:$PATH" "$BASH" "$work/install-checks/install.sh" "${@:3}"
}
if output=$(installer_check 0 1 check_requirements 2>&1); then
  echo "Installer accepted the shell login instead of the agent login" >&2
  exit 1
fi
[ "$output" = "Log in first: gh auth login" ]
installer_check 1 0 check_requirements
installer_check 1 0 copy_script
grep -qx '# agent download' "$work/installer-home/.local/bin/gh-review-notify"

# macOS permits ampersands and angle brackets in directory names.
special_home="$work/home & review"
escaped_home='home &amp; review'
if [ "$(uname)" = Darwin ]; then
  special_home="$work/home & <review>"
  escaped_home='home &amp; &lt;review&gt;'
fi
[ "$(TEST_INSTALL_HOME="$special_home" TEST_AGENT_BIN="$work/install-agent-bin" "$BASH" "$work/install-checks/install.sh" xml_text '&<>')" = '&amp;&lt;&gt;' ]
GH_REVIEW_NOTIFY_INTERVAL=67 GH_REVIEW_NOTIFY_DAYS=8 GH_REVIEW_NOTIFY_BOTS=1 \
  TEST_INSTALL_HOME="$special_home" TEST_AGENT_BIN="$work/install-agent-bin" "$BASH" "$work/install-checks/install.sh" write_agent_plist
plist="$special_home/Library/LaunchAgents/io.github.gh-review-notify.plist"
grep -Fq "$escaped_home/.local/bin/gh-review-notify</string>" "$plist"
grep -Fq "$escaped_home/Library/Logs/gh-review-notify.log</string>" "$plist"
# Verify the actual decoded paths with the native parser on macOS.
if [ "$(uname)" = Darwin ]; then
  plutil -lint "$plist" > /dev/null
  [ "$(plutil -extract StartInterval raw -o - "$plist")" = 67 ]
  [ "$(plutil -extract ProcessType raw -o - "$plist")" = Background ]
  [ "$(plutil -extract RunAtLoad raw -o - "$plist")" = true ]
  [ "$(plutil -extract EnvironmentVariables.GH_REVIEW_NOTIFY_DAYS raw -o - "$plist")" = 8 ]
  [ "$(plutil -extract EnvironmentVariables.GH_REVIEW_NOTIFY_BOTS raw -o - "$plist")" = 1 ]
  [ "$(plutil -extract ProgramArguments.0 raw -o - "$plist")" = "$special_home/.local/bin/gh-review-notify" ]
  [ "$(plutil -extract StandardOutPath raw -o - "$plist")" = "$special_home/Library/Logs/gh-review-notify.log" ]
  [ "$(plutil -extract StandardErrorPath raw -o - "$plist")" = "$special_home/Library/Logs/gh-review-notify.log" ]
fi

# The release scripts read the tags and commits of a scratch repo with fixed
# dates, so the short hashes stay the same. The date stub sets the day.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com GIT_AUTHOR_DATE="@$NOW +0000" GIT_COMMITTER_DATE="@$NOW +0000"
git init -q "$work/repo"
(
  cd "$work/repo" || exit 1
  git commit -q --allow-empty -m "First release"
  git tag v2025.10.29.1
  git commit -q --allow-empty -m "fix: keep the caches" -m "Co-Authored-By: someone <someone@example.com>"
  git commit -q --allow-empty -m "Show the PR title" -m "The reason." -m "Details for developers."
  echo "== next-version.sh"
  PATH="$STUBS:$PATH" sh "$tests/../.github/scripts/next-version.sh"
  echo "== release-notes.sh"
  GITHUB_REPOSITORY=acme/api sh "$tests/../.github/scripts/release-notes.sh" v2025.10.29.2
)
