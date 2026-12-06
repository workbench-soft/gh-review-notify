#!/bin/bash
# A failed durable write must not advance the PR cache or call a notification helper.
# shellcheck source=tests/delivery-fixture.sh
source "$(dirname "$0")/delivery-fixture.sh"
run seed
check test "$result" = 0
# A large history must not evict events that a later PR fetch can return.
old_review=https://github.com/acme/api/pull/1#pullrequestreview-1
old_request=https://github.com/acme/web/pull/3#review-requested-301
check grep -qxF "$old_review" "$seen"
check grep -qxF "$old_request" "$seen"
awk 'BEGIN { for (i = 1; i <= 3001; i++) print "https://github.com/acme/other/pull/1#issuecomment-" i }' >> "$seen"
run seed
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
check grep -qxF "$old_review" "$seen"
check grep -qxF "$old_request" "$seen"
cache="$XDG_CACHE_HOME/gh-review-notify/pr-updated.tsv"
cp "$cache" "$work/old-cache"
mkdir "$pending.next"
run next
check test "$result" = 1
check test ! -s "$NOTIFICATIONS"
check cmp "$cache" "$work/old-cache"
check grep -q 'No notifications were sent' "$work/output"
rmdir "$pending.next"
run next
check test "$result" = 0
check test -s "$NOTIFICATIONS"
if grep -qF "$old_review" "$NOTIFICATIONS"; then
  echo "A previously seeded review was delivered again" >&2
  exit 1
fi
check test ! -s "$pending"

# The missing preferred helper still uses the existing osascript fallback.
rm "$STUBS/terminal-notifier"
printf '#!/bin/bash\nexit 1\n' > "$STUBS/osascript"
run next --test
check test "$result" = 1
check grep -q 'Notification helper failed' "$work/output"
cp "$BASE_STUBS/osascript" "$STUBS/osascript"
run next --test
check test "$result" = 0
check test -s "$NOTIFICATIONS"
echo 'Pass: retained event history, durable-write failure, cache recovery and fallback helper acknowledgement'
