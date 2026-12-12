#!/bin/bash
# A failed transport or malformed JSON must not acknowledge the PR timestamp.
set -euo pipefail
# shellcheck source=src/50-events.sh
source "$(dirname "$0")/../src/50-events.sh"
# shellcheck source=src/80-formatting.sh
source "$(dirname "$0")/../src/80-formatting.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
updated_cache="$work_dir/cache.tsv"
events_file="$work_dir/events.tsv"
my_login=me
show_bots=0
since_time=2026-12-01T00:00:00Z
url=https://github.com/example/repo/pull/1
updated=2026-12-06T00:00:00Z
printf '%s\t%s\t%s\t%s\n' "$url" title "$updated" me > "$work_dir/involved.tsv"
touch "$updated_cache" "$work_dir/asked-me.tsv"

# The fake transport can fail or exit zero with invalid JSON.
gh() {
  local kind
  case "$3" in
    */reviews\?*) kind=reviews ;;
    */issues/*/comments\?*) kind=conversation ;;
    */pulls/*/comments\?*) kind=inline_comments ;;
    *) return 1 ;;
  esac
  if [ "$kind" = "$bad" ]; then
    [ "$failure_mode" != transport ] || return 1
    printf '%s\n' '{broken'
  else
    jq -cn --arg key "$url#$kind" --arg when "$updated" \
      '[{html_url:$key,submitted_at:$when,created_at:$when,state:"APPROVED",user:{login:"other",type:"User"},body:"text",path:"file"}]'
  fi
}

for failure_mode in decode transport; do
  for bad in reviews conversation inline_comments; do
    seeding=0
    poll_partial=0
    : > "$events_file"
    collect_pr_events || exit 1
    test ! -s "$work_dir/next-updated.tsv"
    test "$poll_partial" = 1
    test "$(wc -l < "$events_file" | tr -d ' ')" = 2
    seeding=1
    : > "$events_file"
    if collect_pr_events; then
      echo "Seed accepted $failure_mode failure from $bad" >&2
      exit 1
    fi
    test ! -s "$work_dir/next-updated.tsv"
  done
done
bad=none
seeding=0
poll_partial=0
: > "$events_file"
collect_pr_events || exit 1
printf '%s\t%s\n' "$url" "$updated" > "$work_dir/expected.tsv"
cmp "$work_dir/expected.tsv" "$work_dir/next-updated.tsv"
test "$poll_partial" = 0
test "$(wc -l < "$events_file" | tr -d ' ')" = 3
echo 'Pass: failed transport or decoding retries each event source without discarding valid rows'

# A missing watched input or blocked timestamp file must fail the whole poll.
for seeding in 0 1; do
  rm "$work_dir/asked-me.tsv"
  if collect_pr_events; then
    echo 'Accepted incomplete watched PR list' >&2
    exit 1
  fi
  touch "$work_dir/asked-me.tsv"
  rm -f "$work_dir/next-updated.tsv"
  mkdir "$work_dir/next-updated.tsv"
  if collect_pr_events; then
    echo 'Accepted unwritable timestamp cache' >&2
    exit 1
  fi
  rmdir "$work_dir/next-updated.tsv"
done
echo 'Pass: local PR staging failures stop the poll'
