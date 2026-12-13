# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# Writes url, title, updatedAt and author for each open PR you are part of.
list_involved_prs() {
  local role
  : > "$work_dir/found.json" || return 1
  for role in --author --involves --reviewed-by; do
    search_open_prs "$role" @me >> "$work_dir/found.json" || return 1
  done
  jq -rs 'add | unique_by(.url) | .[] | [.url, .title, .updatedAt, .author.login] | @tsv' "$work_dir/found.json" > "$work_dir/involved.tsv"
}

search_open_prs() {
  search_prs "$@" --state open --updated ">=$since_date"
}

# GitHub search also lists a review asked of a team you belong to. Each hit is
# checked for your own login, and the answer holds until the PR changes again.
collect_review_requests() {
  local url title author updated scope previous cached_scope cached_format cached_row
  search_prs --review-requested @me --state open |
    jq -r '.[] | [.url, .title, .author.login, .updatedAt] | @tsv' > "$work_dir/request-hits.tsv" || return 1

  : > "$work_dir/asked-me.tsv" || return 1
  : > "$work_dir/request-scopes.tsv" || return 1
  while IFS=$'\t' read -r url title author updated; do
    cached_row=$(awk -F'\t' -v u="$url" '$1 == u { print $2 "|" $3 "|" $4; exit }' "$requests_cache") || return 1
    IFS='|' read -r previous cached_scope cached_format <<< "$cached_row"
    scope=""
    [ "$previous" = "$updated" ] && scope=$cached_scope
    [ -n "$scope" ] || scope=$(request_scope "$url") || {
      [ "$seeding" = 0 ] || return 1
      poll_partial=1
      keep_legacy_request_scope "$url" "$previous" "$cached_scope" "$cached_format" || return 1
      continue
    }
    if [ "$scope" = personal ]; then
      printf '%s\t%s\t%s\t%s\n' "$url" "$title" "$updated" "$author" >> "$work_dir/asked-me.tsv" || return 1
      if [ "$cached_format" != timeline-v2 ] || [ "$previous" != "$updated" ] || [ "$seeding" = 1 ]; then
        collect_request_event "$url" "$title" "$author" "$previous" "$cached_scope" "$cached_format" || {
          [ "$?" != 2 ] || return 1
          [ "$seeding" = 0 ] || return 1
          poll_partial=1
          keep_legacy_request_scope "$url" "$previous" "$cached_scope" "$cached_format" || return 1
          continue
        }
      fi
      printf '%s\t%s\tpersonal\ttimeline-v2\n' "$url" "$updated" >> "$work_dir/request-scopes.tsv" || return 1
    else
      printf '%s\t%s\t%s\n' "$url" "$updated" "$scope" >> "$work_dir/request-scopes.tsv" || return 1
    fi
  done < "$work_dir/request-hits.tsv" || return 1
  return 0
}

keep_legacy_request_scope() {
  if [ "$3" = personal ] && [ "$4" != timeline-v2 ]; then
    printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$work_dir/request-scopes.tsv" || return 1
  fi
}

# Fetch the latest named request, not the PR's unrelated updatedAt timestamp.
# Return 2 for local persistence errors; 1 for a failed lookup or decode.
collect_request_event() { # url, escaped title, PR author, previous timestamp, previous scope and format
  local event id when actor key legacy
  parse_pr_url "$1"
  event=$(gh api --paginate "repos/$pr_repo/issues/$pr_number/timeline?per_page=100" |
    jq -rs --arg me "$my_login" '
      [.[][] | select(.event == "review_requested" and .requested_reviewer.login == $me)
        | select(.id != null and .created_at != null)]
      | max_by([.created_at, .id]) // empty
      | [.id, .created_at, (.review_requester.login // .actor.login // "")] | @tsv') || return 1
  [ -n "$event" ] || return 1
  IFS=$'\t' read -r id when actor <<< "$event"
  key="$1#review-requested-$id"
  legacy="$1#review-requested"
  if [ "$5" = personal ] && [ "$6" != timeline-v2 ] && [[ "$when" < "$4" || "$when" = "$4" ]]; then
    migrate_legacy_request_key "$legacy" "$key" || return 2
  fi
  printf '%s\trequest\t%s\t%s\t%s\t%s\t%s\n' \
    "$key" "$when" "${actor:-$3}" "$pr_ref" "$3" "$2" >> "$events_file" || return 2
}

# A missing legacy key can be migrated; an unreadable history stops the poll.
migrate_legacy_request_key() {
  if grep -qxF "$1" "$seen_file"; then
    printf '%s\n' "$2" >> "$seen_file" || return 2
  else
    [ "$?" = 1 ] || return 2
    awk -F'\t' -v OFS='\t' -v old="$1" -v new="$2" \
      '$1 == old { $1 = new } { print }' "$pending_file" > "$pending_file.migrate" &&
      mv "$pending_file.migrate" "$pending_file" || return 2
  fi
}

request_scope() { # PR url; prints personal or team
  local reviewers
  parse_pr_url "$1"
  reviewers=$(gh api "repos/$pr_repo/pulls/$pr_number" --jq '.requested_reviewers[].login' 2> /dev/null) || return 1
  if grep -qxF "$my_login" <<< "$reviewers"; then echo personal; else echo team; fi
}
