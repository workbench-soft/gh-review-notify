#!/bin/bash
# A failed durable write must not advance the PR cache or call a notification helper.
# shellcheck source=tests/delivery-fixture.sh
source "$(dirname "$0")/delivery-fixture.sh"
run seed
check test "$result" = 0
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
echo 'Pass: durable-write failure, cache recovery and fallback helper acknowledgement'
