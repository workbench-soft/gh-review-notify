#!/bin/bash
# Exercise repeat requests, failed timeline lookups, delivery retry and legacy cache migration.
# shellcheck source=tests/delivery-fixture.sh
source "$(dirname "$0")/delivery-fixture.sh"
case_dir="$work/requests"
cp -R "$tests/fixtures/seed" "$case_dir"
url=https://github.com/acme/web/pull/3
timeline="$case_dir/repos_acme_web_issues_3_timeline.json"
hits="$case_dir/search--review-requested.json"
poll() {
  : > "$GH_CALLS"
  : > "$NOTIFICATIONS"
  result=0
  FIXTURES="$case_dir" bash "$work/notify" > "$work/output" 2>&1 || result=$?
}
update_request() {
  jq --arg t "$2" '.[0].updatedAt = $t' "$hits" > "$hits.next"
  mv "$hits.next" "$hits"
  jq --argjson id "$1" --arg t "$2" '. + [.[0] | .id = $id | .created_at = $t]' "$timeline" > "$timeline.next"
  mv "$timeline.next" "$timeline"
}
poll
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
check grep -qxF "$url#review-requested-301" "$seen"

update_request 302 2025-10-29T09:00:00Z
touch "$timeline.fail"
poll
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
rm "$timeline.fail"
export NOTIFIER_MODE=fail
poll
check test "$result" = 1
check grep -qF "$url#review-requested-302" "$pending"
export NOTIFIER_MODE=ok
poll
check test "$result" = 0
check test "$(grep -c 'Review requested' "$NOTIFICATIONS")" = 1
check grep -qF -- "-open $url" "$NOTIFICATIONS"
check test ! -s "$pending"
poll
check test ! -s "$NOTIFICATIONS"
# A comment or other unrelated update must not notify again.
jq '.[0].updatedAt = "2025-10-29T10:00:00Z"' "$hits" > "$hits.next"
mv "$hits.next" "$hits"
poll
check test ! -s "$NOTIFICATIONS"

# An upgrade with an acknowledged legacy key and matching cache stays quiet.
printf '%s#review-requested\n' "$url" > "$seen"
printf '%s\t2025-10-29T10:00:00Z\tpersonal\n' "$url" > "$XDG_CACHE_HOME/gh-review-notify/review-requests.tsv"
touch "$timeline.fail"
poll
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
rm "$timeline.fail"
poll
check test "$result" = 0
check test ! -s "$NOTIFICATIONS"
check grep -qxF "$url#review-requested-302" "$seen"
update_request 303 2025-10-29T11:00:00Z
poll
check test "$result" = 0
check test "$(grep -c 'Review requested' "$NOTIFICATIONS")" = 1
check grep -qxF "$url#review-requested-303" "$seen"

# Upgrade a legacy pending request without sending a duplicate payload.
printf '%s\n' "$url#review-requested-302" > "$seen"
printf '%s\trequest\t2025-10-29T11:00:00Z\tgail\tweb#3\tgail\tNew header\n' "$url#review-requested" > "$pending"
printf '%s\t2025-10-29T11:00:00Z\tpersonal\n' "$url" > "$XDG_CACHE_HOME/gh-review-notify/review-requests.tsv"
poll
check test "$result" = 0
check test "$(grep -c 'Review requested' "$NOTIFICATIONS")" = 1
check test ! -s "$pending"
check grep -qxF "$url#review-requested-303" "$seen"
echo 'Pass: repeated requests, unchanged polls, retry and legacy cache migration'
