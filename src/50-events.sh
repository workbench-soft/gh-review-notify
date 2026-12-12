# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# Reads the reviews and comments of each PR whose updatedAt moved since the last run.
# A seed reads them all, since a PR it skips would pop up its past events later.
collect_pr_events() {
  local url title updated pr_author
  sort -t$'\t' -k1,1 -u "$work_dir/involved.tsv" "$work_dir/asked-me.tsv" > "$work_dir/watched.tsv" || return 1

  : > "$work_dir/next-updated.tsv" || return 1
  while IFS=$'\t' read -r url title updated pr_author; do
    if [ "$seeding" = 0 ] && [ "$(cached_value "$updated_cache" "$url" 2)" = "$updated" ]; then
      printf '%s\t%s\n' "$url" "$updated" >> "$work_dir/next-updated.tsv" || return 1
      continue
    fi

    # After a failed call or decode the PR stays out of the cache, so the next run reads it again.
    # The first run stops instead, since the next run would show the events it missed.
    if fetch_pr_event_rows "$url" "$title" "$pr_author" >> "$events_file"; then
      printf '%s\t%s\n' "$url" "$updated" >> "$work_dir/next-updated.tsv" || return 1
    else
      [ "$seeding" = 0 ] || return 1
      poll_partial=1
    fi
  done < "$work_dir/watched.tsv" || return 1
  return 0
}

# Fetch and decode all three sources, even after a failure, so successful rows
# can still enter the durable queue. A nonzero result prevents cache acknowledgement.
fetch_pr_event_rows() { # PR url, escaped title, PR author
  local failed=0
  parse_pr_url "$1"
  gh api --paginate "repos/$pr_repo/pulls/$pr_number/reviews?per_page=100" > "$work_dir/reviews.json" 2> /dev/null || failed=1
  gh api --paginate "repos/$pr_repo/issues/$pr_number/comments?since=$since_time&per_page=100" > "$work_dir/conversation.json" 2> /dev/null || failed=1
  gh api --paginate "repos/$pr_repo/pulls/$pr_number/comments?since=$since_time&per_page=100" > "$work_dir/diff.json" 2> /dev/null || failed=1
  # The title comes from a TSV row, and pr_event_rows escapes it again.
  pr_event_rows "$(from_tsv "$2")" "$3" || failed=1
  return "$failed"
}

# Prints a row per review or comment by another person:
# key, kind, time, actor, PR, PR author, text.
pr_event_rows() { # title, PR author
  local failed=0
  local args=(--arg me "$my_login" --arg since "$since_time" --arg pr "$pr_ref" --arg title "$1" --arg author "$2" --arg bots "$show_bots")
  # shellcheck disable=SC2016 # jq expands these, not bash.
  local by_others='def by_others: select(.user.login != $me) | select($bots == "1" or .user.type != "Bot");
    def one_line: gsub("\r\n"; " ") | gsub("[\r\n\t]"; " ");'

  # An empty COMMENTED review only wraps inline comments, and those come one by one below.
  jq -r "${args[@]}" "$by_others"'
    .[]
    | by_others
    | select(.submitted_at > $since)
    | select(.state != "COMMENTED" or (.body // "") != "")
    | [ .html_url,
        (if .state == "APPROVED" then "approved"
         elif .state == "CHANGES_REQUESTED" then "changes"
         else "review" end),
        .submitted_at,
        .user.login,
        $pr,
        $author,
        (if (.body // "") == "" then $title else .body[0:150] | one_line end) ]
    | @tsv' "$work_dir/reviews.json" 2> /dev/null || failed=1

  # GitHub's since= keeps comments edited after that time, old ones too.
  # Diff comments keep it: a draft review can hold comments older than the window.
  jq -r "${args[@]}" "$by_others"'
    .[]
    | by_others
    | select(.created_at > $since)
    | [.html_url, "comment", .created_at, .user.login, $pr, $author, ((.body // "")[0:150] | one_line)]
    | @tsv' "$work_dir/conversation.json" 2> /dev/null || failed=1

  jq -r "${args[@]}" "$by_others"'
    .[]
    | by_others
    | [.html_url, "comment", .created_at, .user.login, $pr, $author, (.path // "") + ": " + ((.body // "")[0:120] | one_line)]
    | @tsv' "$work_dir/diff.json" 2> /dev/null || failed=1
  return "$failed"
}
