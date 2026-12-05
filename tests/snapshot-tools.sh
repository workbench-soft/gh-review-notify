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
