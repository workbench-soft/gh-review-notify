#!/bin/bash
# Exercise the real notification row formatter without sending notifications.
set -euo pipefail
# shellcheck source=src/50-events.sh
source "$(dirname "$0")/../src/50-events.sh"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
# The sourced formatter consumes these fixture variables.
export work_dir
export my_login=me
export since_time=2026-12-12T00:00:00Z
export pr_ref=repo#1
export show_bots=0
jq -n '
  def review($body; $state): {
    html_url:"https://github.com/example/repo/pull/1#review",
    user:{login:"alice",type:"User"}, submitted_at:"2026-12-13T00:00:00Z",
    body:$body, state:$state
  };
  [review("a"*150;"APPROVED"),review("b"*151;"CHANGES_REQUESTED"),review("";"APPROVED")]
' > "$work_dir/reviews.json"
jq -n '
  def comment($body): {
    html_url:"https://github.com/example/repo/pull/1#comment",
    user:{login:"alice",type:"User"}, created_at:"2026-12-13T00:00:00Z",
    body:$body,path:"a.kt"
  };
  [comment("hello\r\nworld\t!"),comment("é"*151)]
' > "$work_dir/conversation.json"
jq '[.[0] | .body = ("x"*121)]' "$work_dir/conversation.json" > "$work_dir/diff.json"
title=$(jq -nr '"t"*151')
pr_event_rows "$title" me | jq -R -s -e '
  split("\n") | map(select(length > 0) | split("\t")[6]) ==
  ["a"*150, ("b"*149+"…"), ("t"*149+"…"), "hello world !",
    ("é"*149+"…"), ("a.kt: "+"x"*119+"…")]
' > /dev/null

# AppleScript fallback must preserve literal quotes and backslashes.
# shellcheck source=src/80-formatting.sh
source "$(dirname "$0")/../src/80-formatting.sh"
[ "$(applescript_text '')" = '""' ]
[ "$(applescript_text 'a"b')" = '"a\"b"' ]
[ "$(applescript_text 'a\b')" = '"a\\b"' ]
[ "$(applescript_text 'a\"b')" = '"a\\\"b"' ]
