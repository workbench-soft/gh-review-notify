# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# Writes url, title, updatedAt and author for each open PR you are part of.
list_involved_prs() {
  local role
  : > "$work_dir/found.json"
  for role in --author --involves --reviewed-by; do
    search_open_prs "$role" @me >> "$work_dir/found.json" || return 1
  done
  jq -rs 'add | unique_by(.url) | .[] | [.url, .title, .updatedAt, .author.login] | @tsv' "$work_dir/found.json" > "$work_dir/involved.tsv"
}

search_open_prs() {
  gh search prs "$@" --state open --updated ">=$since_date" --sort updated --limit 100 --json url,title,updatedAt,author
}

# Searches keep 100 hits, newest first: best match, the default, could drop
# a fresh request once your teams have more than 100 open.
# GitHub search also lists a review asked of a team you belong to. Each hit is
# checked for your own login, and the answer holds until the PR changes again.
collect_review_requests() {
  local url title author updated scope
  gh search prs --review-requested @me --state open --sort updated --limit 100 --json url,title,author,updatedAt --jq \
    '.[] | [.url, .title, .author.login, .updatedAt] | @tsv' > "$work_dir/request-hits.tsv" || return 1

  : > "$work_dir/asked-me.tsv"
  : > "$work_dir/request-scopes.tsv"
  while IFS=$'\t' read -r url title author updated; do
    scope=""
    [ "$(cached_value "$requests_cache" "$url" 2)" = "$updated" ] && scope=$(cached_value "$requests_cache" "$url" 3)
    # A failed lookup leaves the PR out of the cache, so the next run asks again.
    # The first run stops instead, since it can't record the PR's events.
    [ -n "$scope" ] || scope=$(request_scope "$url") || {
      [ "$seeding" = 0 ] || return 1
      continue
    }
    printf '%s\t%s\t%s\n' "$url" "$updated" "$scope" >> "$work_dir/request-scopes.tsv"
    [ "$scope" = "personal" ] || continue

    printf '%s\t%s\t%s\t%s\n' "$url" "$title" "$updated" "$author" >> "$work_dir/asked-me.tsv"
    parse_pr_url "$url"
    printf '%s#review-requested\trequest\t%s\t%s\t%s\t%s\t%s\n' \
      "$url" "$updated" "$author" "$pr_ref" "$author" "$title" >> "$events_file"
  done < "$work_dir/request-hits.tsv"
  return 0
}

request_scope() { # PR url; prints personal or team
  local reviewers
  parse_pr_url "$1"
  reviewers=$(gh api "repos/$pr_repo/pulls/$pr_number" --jq '.requested_reviewers[].login' 2> /dev/null) || return 1
  if grep -qxF "$my_login" <<< "$reviewers"; then echo personal; else echo team; fi
}
