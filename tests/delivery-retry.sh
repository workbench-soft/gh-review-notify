#!/bin/bash
# Exercise real script processes with fake GitHub/notification helpers.
# shellcheck source=tests/delivery-fixture.sh
source "$(dirname "$0")/delivery-fixture.sh"
run seed
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
check test ! -s "$pending"
cp "$seen" "$work/seeded"

export NOTIFIER_MODE=fail
run next
check test "$result" = 1
check test -s "$pending"
check test ! -s "$NOTIFICATIONS"
check cmp "$seen" "$work/seeded"
check grep -q 'Kept pending for the next check' "$work/output"
total=$(wc -l < "$pending")
run next --status
check grep -Eq 'pending: +[1-9][0-9]* events' "$work/output"
run next --test
check test "$result" = 1
check grep -q 'Notification helper failed' "$work/output"
if grep -q 'Sent a test notification' "$work/output"; then exit 1; fi

# Retry unchanged PRs. Successful individual notifications leave only the failed group.
export NOTIFIER_MODE=groups
run next
check test "$result" = 1
check test -s "$NOTIFICATIONS"
remaining=$(wc -l < "$pending")
check test "$remaining" -gt 4
check test "$remaining" -lt "$total"
if grep -q '^api --paginate' "$GH_CALLS"; then exit 1; fi

# A new process can deliver the retained payload even after its search window expires.
export NOTIFIER_MODE=ok NOW=1762603200
run next
check test "$result" = 0
check test ! -s "$pending"
check test "$(grep -c '^-title ' "$NOTIFICATIONS")" = 1
check grep -q 'new comments' "$NOTIFICATIONS"
run next
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
check test ! -s "$pending"

# A complete poll can still have notifications waiting for delivery.
rm -rf "$XDG_CACHE_HOME"
export NOW=1761739320
run seed
check test "$result" = 0
cp -R "$tests/fixtures/next" "$work/complete"
rm "$work/complete/repos_acme_web_pulls_7.json.fail"
printf '%s\n' '{"requested_reviewers":[]}' > "$work/complete/repos_acme_web_pulls_7.json"
delivery_result=0
NOTIFIER_MODE=fail FIXTURES="$work/complete" bash "$work/notify" > "$work/output" 2>&1 || delivery_result=$?
check test "$delivery_result" = 1
check test -s "$pending"
run next --status
check grep -q '^last completed poll: .* (delivery pending)$' "$work/output"
echo 'Pass: failed, partial, grouped, expired-window and confirmed delivery recovery'
