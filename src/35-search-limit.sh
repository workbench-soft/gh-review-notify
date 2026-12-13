# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# gh paginates up to GitHub's search ceiling. Warn instead of silently truncating.
search_prs() {
  local rows count
  rows=$(gh search prs "$@" --sort updated --limit 1000 --json url,title,updatedAt,author) || return 1
  count=$(jq -er '
    if type == "array" and all(.[];
      .url | type == "string" and test("^https://github[.]com/[A-Za-z0-9-]+/[A-Za-z0-9_.-]+/pull/[1-9][0-9]*$"))
    then length else error("expected PR array with valid URLs") end
  ' <<< "$rows") || return 1
  if [ "$count" -ge 1000 ]; then
    echo "$(date '+%F %T') GitHub search reached 1000 PRs; results may be incomplete." >&2
    : > "$work_dir/search-limited" || return 1
  fi
  printf '%s\n' "$rows"
}
