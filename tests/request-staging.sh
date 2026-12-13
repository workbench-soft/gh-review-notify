#!/bin/bash
# Local staging errors must stop both regular polls and seeds.
set -euo pipefail
# shellcheck source=src/40-search.sh
source "$(dirname "$0")/../src/40-search.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
fixture_url=https://github.com/example/repo/pull/1
fixture_updated=2026-12-07T00:00:00Z
my_login=me
requests_cache="$work_dir/cache.tsv"
seen_file="$work_dir/seen.txt"
pending_file="$work_dir/pending.tsv"
events_file="$work_dir/events.tsv"
touch "$requests_cache" "$seen_file" "$pending_file"
builtin printf '%s\t%s\tpersonal\n' "$fixture_url" 2026-12-06T00:00:00Z > "$requests_cache"
search_prs() { echo '[]'; }
gh() { echo '[]'; }
jq() {
  if [ "$1" = -r ]; then
    builtin printf '%s\t%s\t%s\t%s\n' "$fixture_url" title other "$fixture_updated"
  else
    builtin printf '%s\t%s\t%s\n' 42 "$fixture_updated" other
  fi
}
parse_pr_url() {
  pr_repo=example/repo
  pr_number=1
  pr_ref=repo#1
}
request_scope() {
  [ "$fixture_scope" != failed ] || return 1
  echo "$fixture_scope"
}
printf() {
  [ "$1" != "$bad_format" ] || return 1
  local format=$1
  shift
  case "$format" in
    '%s\t%s\t%s\t%s\n') builtin printf '%s\t%s\t%s\t%s\n' "$@" ;;
    '%s\t%s\tpersonal\ttimeline-v2\n') builtin printf '%s\t%s\tpersonal\ttimeline-v2\n' "$@" ;;
    '%s\trequest\t%s\t%s\t%s\t%s\t%s\n') builtin printf '%s\trequest\t%s\t%s\t%s\t%s\t%s\n' "$@" ;;
    '%s\t%s\t%s\n') builtin printf '%s\t%s\t%s\n' "$@" ;;
    '%s\n') builtin printf '%s\n' "$@" ;;
    *) return 1 ;;
  esac
}
expect_failure() {
  if collect_review_requests; then
    echo "Accepted failed staging: $fixture_scope $bad_format" >&2
    exit 1
  fi
}
bad_format=none
fixture_scope=personal
for seeding in 0 1; do
  for file in asked-me.tsv request-scopes.tsv; do
    rm -f "$work_dir/$file"
    mkdir "$work_dir/$file"
    expect_failure
    rmdir "$work_dir/$file"
  done
  for bad_format in '%s\t%s\t%s\t%s\n' '%s\t%s\tpersonal\ttimeline-v2\n' '%s\trequest\t%s\t%s\t%s\t%s\t%s\n'; do
    expect_failure
  done
  fixture_scope=team
  bad_format='%s\t%s\t%s\n'
  expect_failure
  fixture_scope=personal
  bad_format=none
done
# A failed lookup retains the legacy scope only if the staging write succeeds.
seeding=0
fixture_scope=failed
bad_format='%s\t%s\t%s\n'
expect_failure
bad_format=none
collect_review_requests
test -s "$work_dir/request-scopes.tsv"
fixture_scope=personal
: > "$events_file"
collect_review_requests
grep -qF "$fixture_url#review-requested-42" "$events_file"
grep -qF timeline-v2 "$work_dir/request-scopes.tsv"
# An unreadable history is a local persistence error, not a missing legacy key.
builtin printf '%s\t%s\tpersonal\n' "$fixture_url" "$fixture_updated" > "$requests_cache"
builtin printf '%s\trequest\t%s\tother\trepo#1\tother\ttitle\n' "$fixture_url#review-requested" "$fixture_updated" > "$pending_file"
cp "$pending_file" "$work_dir/pending-before.tsv"
seen_file="$work_dir/missing-history"
: > "$events_file"
expect_failure
test ! -s "$events_file"
cmp "$pending_file" "$work_dir/pending-before.tsv"
test ! -e "$pending_file.migrate"
echo 'Pass: review request staging failures stop the poll'
