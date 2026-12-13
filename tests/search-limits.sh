#!/bin/bash
# Exercise pagination coverage, the API ceiling and search failures without GitHub.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=src/35-search-limit.sh
source "$root/src/35-search-limit.sh"
# shellcheck source=src/40-search.sh
source "$root/src/40-search.sh"
# shellcheck source=src/80-formatting.sh
source "$root/src/80-formatting.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
since_date=2025-10-26
requests_cache="$work_dir/requests.tsv"
events_file="$work_dir/events.tsv"
seeding=0
search_count=101
search_fail=0
search_payload=''
touch "$requests_cache" "$events_file"

# Model gh's --limit so the old 100-hit implementation fails this test.
gh() {
  local limit=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --limit)
        limit=$2
        shift
        ;;
    esac
    shift
  done
  [ "$search_fail" = 0 ] || return 1
  if [ -n "$search_payload" ]; then
    printf '%s\n' "$search_payload"
    return 0
  fi
  [ "$limit" -le "$search_count" ] || limit=$search_count
  jq -n --argjson n "$limit" '
    [range(1; $n + 1) | {
      url: ("https://github.com/acme/test/pull/" + tostring),
      title: "Example", updatedAt: "2025-10-29T09:00:00Z",
      author: {login: "alice"}
    }]'
}

request_scope() {
  case "$1" in
    */101) echo personal ;;
    *) echo team ;;
  esac
}

collect_request_event() {
  printf '%s\n' "$1" >> "$events_file"
}

list_involved_prs 2> "$work_dir/log"
test "$(wc -l < "$work_dir/involved.tsv" | tr -d ' ')" = 101
grep -q 'pull/101' "$work_dir/involved.tsv"
test ! -s "$work_dir/log"

collect_review_requests 2> "$work_dir/log"
test "$(wc -l < "$work_dir/request-hits.tsv" | tr -d ' ')" = 101
test "$(cat "$events_file")" = https://github.com/acme/test/pull/101
test ! -s "$work_dir/log"

# The poll reads this marker to distinguish a partial search from a complete one.
search_count=999
search_open_prs --author @me > "$work_dir/results" 2> "$work_dir/log"
test "$(jq length "$work_dir/results")" = 999
test ! -s "$work_dir/log"
test ! -e "$work_dir/search-limited"
search_count=1000
search_open_prs --author @me > "$work_dir/results" 2> "$work_dir/log"
test "$(jq length "$work_dir/results")" = 1000
grep -q 'results may be incomplete' "$work_dir/log"
test -f "$work_dir/search-limited"

search_fail=1
if search_open_prs --author @me || collect_review_requests; then
  echo "Failed search reported success" >&2
  exit 1
fi
# Reject the whole response before callers can consume a malformed PR URL.
search_fail=0
for search_payload in '[{}]' '[{"url":null}]' \
  '[{"url":"https://github.com/acme/test/issues/1"}]' \
  '[{"url":"https://github.com/acme/test/pull/1"},{"url":"invalid"}]'; do
  if search_open_prs --author @me > "$work_dir/results" 2> "$work_dir/log"; then
    echo "Malformed PR URL reported success" >&2
    exit 1
  fi
  test ! -s "$work_dir/results"
done
search_payload='[]'
search_open_prs --author @me > "$work_dir/results"
test "$(jq length "$work_dir/results")" = 0
echo 'Pass: 101 unique PRs, personal request beyond 100, search ceiling and failures'
