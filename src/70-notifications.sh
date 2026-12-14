# shellcheck shell=bash disable=SC2034,SC2154,SC2329
deliver_notifications() {
  local count url status failed=0
  # An approval or a change request stays separate from a batch of comments.
  awk -F'\t' '$2 != "comment"' "$work_dir/fresh.tsv" > "$work_dir/alone.tsv" || return 1
  awk -F'\t' '$2 == "comment"' "$work_dir/fresh.tsv" > "$work_dir/comments.tsv" || return 1
  awk -F'\t' '{ split($1, a, "#"); print a[1] }' "$work_dir/comments.tsv" |
    sort | uniq -c > "$work_dir/groups.tsv" || return 1
  notify_each "$work_dir/alone.tsv" || {
    status=$?
    [ "$status" -ne 2 ] || return 1
    failed=1
  }
  while read -r count url; do
    notify_comment_group "$count" "$url" || {
      status=$?
      [ "$status" -ne 2 ] || return 1
      failed=1
    }
  done < "$work_dir/groups.tsv"
  return "$failed"
}

# Return 2 on acknowledgement failure, just like notify_each.
notify_comment_group() { # count, PR url
  local count=$1 url=$2 rows="$work_dir/pr-comments.tsv" last who
  awk -F'\t' -v u="$url#" 'index($1, u) == 1' "$work_dir/comments.tsv" > "$rows" || return 1
  if [ "$count" -le 4 ]; then
    notify_each "$rows"
    return $?
  fi
  if ! last=$(sort -t$'\t' -k3,3 "$rows" | tail -1) ||
    ! who=$(cut -f4 "$rows" | sort -u | paste -sd "," - | sed 's/,/, /g'); then
    return 1
  fi
  if show_notification "💬 $count new comments · $(cut -f5 <<< "$last")" \
    "$(subtitle_for "$who" "$(cut -f6 <<< "$last")" "$(cut -f3 <<< "$last")")" \
    "$(from_tsv "$(cut -f7 <<< "$last")")" "$url"; then
    cut -f1 "$rows" >> "$seen_file" || return 2
  else
    delivery_failed "$(cut -f5 <<< "$last")"
    return 1
  fi
}

# Return 2 on acknowledgement failure so the caller stops all delivery.
notify_each() {
  local row key kind when actor pr pr_author text failed=0
  # Bash read collapses adjacent IFS whitespace. Split each tab explicitly.
  while IFS= read -r row; do
    key=${row%%$'\t'*}
    row=${row#*$'\t'}
    kind=${row%%$'\t'*}
    row=${row#*$'\t'}
    when=${row%%$'\t'*}
    row=${row#*$'\t'}
    actor=${row%%$'\t'*}
    row=${row#*$'\t'}
    pr=${row%%$'\t'*}
    row=${row#*$'\t'}
    pr_author=${row%%$'\t'*}
    text=${row#*$'\t'}
    if show_notification "$(kind_label "$kind") · $pr" \
      "$(subtitle_for "$actor" "$pr_author" "$when")" \
      "$(from_tsv "$text")" "${key%#review-requested*}"; then
      printf '%s\n' "$key" >> "$seen_file" || return 2
    else
      delivery_failed "$pr"
      failed=1
    fi
  done < "$1"
  return "$failed"
}
